import 'dart:async';

import 'package:flutter/services.dart';

import '../core/log.dart';
import '../core/result.dart';
import '../domain/models/mission.dart';
import '../domain/rep/rep_state_machine.dart' show RepPhase;

/// A decoded event from `dev.reveille/mission/reps`.
class MissionEvent {
  const MissionEvent({
    required this.type,
    required this.phase,
    required this.reps,
    required this.remaining,
    required this.confidence,
    this.hint,
    this.landmarks = const <double>[],
    this.fps,
    this.angle,
    this.depth,
    this.gates = const <String, bool>{},
    this.landmarkConfidence = const <int, double>{},
    this.lockedSide,
    this.sideMargin,
    this.signals = const <String, double>{},
    this.displacement,
  });

  final MissionEventType type;
  final RepPhase phase;
  final int reps;
  final int remaining;
  final double confidence;

  /// A stable key, never display text. Mapped to copy in `l10n/strings.dart`.
  final String? hint;

  /// Flattened `[x, y, confidence] * N` for the skeleton overlay.
  ///
  /// The one exception to "no pixel data across the bridge", and a deliberate
  /// one: 33 landmarks × 3 floats is under 400 bytes.
  final List<double> landmarks;

  /// Debug-only, for the P2-13 tuning HUD. Absent from release payloads —
  /// native drops the block at the channel boundary. [angle] is the exception;
  /// see below.
  final double? fps;

  /// Primary joint angle in degrees: knee for squats, elbow for pushups.
  ///
  /// The one field in this block that **ships in release**. P2-20 derives a
  /// user's personal range of motion from it, so it is a feature input rather
  /// than an instrument — dropping it would give release builds a calibration
  /// flow that silently never worked.
  final double? angle;

  /// 0..1, where 1.0 is full depth.
  final double? depth;

  /// Per-gate pass/fail. A gate **absent** from this map does not apply in the
  /// current phase, which is not the same as failing.
  final Map<String, bool> gates;

  /// Confidence per required landmark, keyed by landmark index.
  final Map<int, double> landmarkConfidence;

  final String? lockedSide;

  /// Confidence margin between the locked and rejected limb chains. Small
  /// means a near head-on view, which is a placement problem.
  final double? sideMargin;

  final Map<String, double> signals;
  final double? displacement;

  bool get isRepCompletion => type == MissionEventType.rep;
}

enum MissionEventType {
  phase,
  rep,
  hint,
  complete,
  error;

  static MissionEventType? fromWire(String? name) {
    for (final t in MissionEventType.values) {
      if (t.name == name) return t;
    }
    return null;
  }
}

enum MissionFailure {
  cameraDenied,
  cameraUnavailable,
  unavailable,
  unknown;

  static MissionFailure fromReason(String? reason) => switch (reason) {
    'camera_denied' => MissionFailure.cameraDenied,
    'camera_unavailable' => MissionFailure.cameraUnavailable,
    _ => MissionFailure.unknown,
  };
}

/// Dart side of `dev.reveille/mission` and its event stream.
///
/// The only place these channels are touched.
class MissionChannel {
  const MissionChannel({
    MethodChannel method = const MethodChannel(methodChannelName),
    EventChannel events = const EventChannel(eventChannelName),
  }) : this._(method, events);

  const MissionChannel._(this._method, this._events);

  final MethodChannel _method;
  final EventChannel _events;

  static const String methodChannelName = 'dev.reveille/mission';
  static const String eventChannelName = 'dev.reveille/mission/reps';

  Future<Result<void, MissionFailure>> start({
    required ExerciseType exercise,
    required int repTarget,
    String cameraFacing = 'front',
  }) async {
    try {
      final reply = await _method
          .invokeMapMethod<String, Object?>('start', <String, Object?>{
            'exercise': exercise.wireName,
            'repTarget': repTarget,
            'cameraFacing': cameraFacing,
          });

      if (reply?['started'] == true) {
        return const Ok<void, MissionFailure>(null);
      }

      final failure = MissionFailure.fromReason(reply?['reason'] as String?);
      AppLog.warn('Mission did not start: ${failure.name}', name: 'mission');
      return Err<void, MissionFailure>(failure);
    } on PlatformException catch (e, s) {
      AppLog.error('start failed', name: 'mission', err: e, stackTrace: s);
      return const Err<void, MissionFailure>(MissionFailure.unknown);
    } on MissingPluginException {
      return const Err<void, MissionFailure>(MissionFailure.unavailable);
    }
  }

  /// Stops the engine and releases the camera.
  ///
  /// Must succeed on every exit path — completion, abort, and error. A camera
  /// left bound keeps the foreground service alive and the torch of a
  /// privacy-indicator light on, which is exactly the impression this app
  /// cannot afford to give.
  Future<Result<void, MissionFailure>> stop() async {
    try {
      final reply = await _method.invokeMapMethod<String, Object?>('stop');
      return reply?['ok'] == true
          ? const Ok<void, MissionFailure>(null)
          : const Err<void, MissionFailure>(MissionFailure.unknown);
    } on PlatformException catch (e, s) {
      AppLog.error('stop failed', name: 'mission', err: e, stackTrace: s);
      return const Err<void, MissionFailure>(MissionFailure.unknown);
    } on MissingPluginException {
      return const Err<void, MissionFailure>(MissionFailure.unavailable);
    }
  }

  /// Returns the engine to calibrating without tearing down the camera.
  Future<Result<void, MissionFailure>> recalibrate() async {
    try {
      final reply = await _method.invokeMapMethod<String, Object?>(
        'recalibrate',
      );
      return reply?['ok'] == true
          ? const Ok<void, MissionFailure>(null)
          : const Err<void, MissionFailure>(MissionFailure.unknown);
    } on PlatformException catch (e, s) {
      AppLog.error(
        'recalibrate failed',
        name: 'mission',
        err: e,
        stackTrace: s,
      );
      return const Err<void, MissionFailure>(MissionFailure.unknown);
    } on MissingPluginException {
      return const Err<void, MissionFailure>(MissionFailure.unavailable);
    }
  }

  /// The rep event stream.
  ///
  /// **Malformed events are dropped and logged, never thrown.** The mission is
  /// the one place in the app where an exception is unrecoverable in the worst
  /// possible way: the alarm is ringing, the camera is up, and a crash would
  /// leave the user with no way to silence it short of a reboot. A single bad
  /// frame is not worth that, so anything unparseable is discarded and the
  /// stream carries on.
  Stream<MissionEvent> events() => _events
      .receiveBroadcastStream()
      .map(decode)
      .where((e) => e != null)
      .cast<MissionEvent>();

  /// Decodes one raw event, or null if it is unusable.
  ///
  /// Exposed for testing: the parsing rules are the interesting part, and they
  /// are easier to pin directly than through a stream.
  static MissionEvent? decode(Object? raw) {
    if (raw is! Map) {
      AppLog.warn('Dropped a non-map mission event', name: 'mission');
      return null;
    }

    final map = raw.cast<Object?, Object?>();
    final type = MissionEventType.fromWire(map['type'] as String?);
    if (type == null) {
      AppLog.warn(
        'Dropped a mission event with unknown type "${map['type']}"',
        name: 'mission',
      );
      return null;
    }

    return MissionEvent(
      type: type,
      phase: _phase(map['phase'] as String?),
      reps: _int(map['reps']),
      remaining: _int(map['remaining']),
      confidence: _double(map['confidence']) ?? 0,
      hint: map['hint'] as String?,
      landmarks: _doubleList(map['landmarks']),
      fps: _double(map['fps']),
      angle: _double(map['angle']),
      depth: _double(map['depth']),
      gates: _boolMap(map['gates']),
      landmarkConfidence: _indexedDoubleMap(map['landmarkConfidence']),
      lockedSide: map['lockedSide'] as String?,
      sideMargin: _double(map['sideMargin']),
      signals: _doubleMap(map['signals']),
      displacement: _double(map['displacement']),
    );
  }

  static RepPhase _phase(String? name) {
    for (final p in RepPhase.values) {
      if (p.name == name) return p;
    }
    // An unrecognised phase is not worth dropping the whole event over — the
    // rep count in it is still useful.
    return RepPhase.idle;
  }

  static int _int(Object? v) => switch (v) {
    final int i => i,
    final num n => n.toInt(),
    _ => 0,
  };

  static double? _double(Object? v) => switch (v) {
    final double d => d,
    final num n => n.toDouble(),
    _ => null,
  };

  static List<double> _doubleList(Object? v) {
    if (v is! List) return const <double>[];
    return v.whereType<num>().map((n) => n.toDouble()).toList();
  }

  static Map<String, bool> _boolMap(Object? v) {
    if (v is! Map) return const <String, bool>{};
    final out = <String, bool>{};
    v.forEach((key, value) {
      if (key is String && value is bool) out[key] = value;
    });
    return out;
  }

  /// Landmark indices arrive as strings: the standard message codec has no
  /// integer-keyed map, and silently stringifying on one side only is how a
  /// HUD ends up showing an empty confidence table on device but a full one in
  /// tests.
  static Map<int, double> _indexedDoubleMap(Object? v) {
    if (v is! Map) return const <int, double>{};
    final out = <int, double>{};
    v.forEach((key, value) {
      final index = key is int ? key : int.tryParse('$key');
      if (index != null && value is num) out[index] = value.toDouble();
    });
    return out;
  }

  static Map<String, double> _doubleMap(Object? v) {
    if (v is! Map) return const <String, double>{};
    final out = <String, double>{};
    v.forEach((key, value) {
      if (key is String && value is num) out[key] = value.toDouble();
    });
    return out;
  }
}
