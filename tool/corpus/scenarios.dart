// The synthetic evaluation set: which motions, seen how, in what conditions.
// Positives are sets of real reps the engine should count; negatives are
// things it must not count. See synthetic.dart for why this is weak evidence.
import 'dart:math';

import 'synthetic.dart';

const _clean = Conditions();
const _noisy = Conditions(sigma: 0.008, confidence: 0.85);
const _dark = Conditions(
  sigma: 0.014,
  confidence: 0.72,
  dropout: 0.04,
  fps: 16,
);

Conditions _at(Conditions c, double yaw, {double far = 0.85}) => Conditions(
  yaw: yaw,
  sigma: c.sigma,
  confidence: c.confidence,
  farConfidence: far,
  dropout: c.dropout,
  fps: c.fps,
  scale: c.scale,
);

var _seed = 1000;

Clip _set(
  String name,
  String exercise,
  Conditions c,
  Pose Function(double q) pose, {
  int reps = 6,
  int periodMs = 2400,
  double lo = 0,
  double hi = 1,
  bool counts = true,
}) {
  final plan = RepPlan(reps, periodMs);
  return render(
    name,
    exercise,
    _seed++,
    c,
    durationMs: plan.durationMs,
    poseAt: (ms) => pose(lo + (hi - lo) * plan.depth(ms)),
    truthAt: (ms) => counts ? plan.truth(ms) : 0,
  );
}

/// Standing or planking and shifting about, never doing a rep.
Clip _fidget(
  String name,
  String exercise,
  Conditions c,
  Pose Function(double q) pose, {
  double sway = 0.12,
}) => render(
  name,
  exercise,
  _seed++,
  c,
  durationMs: 20000,
  poseAt: (ms) => pose(sway + sway * sin(ms / 700) * sin(ms / 2300)),
  truthAt: (_) => 0,
);

/// A set done properly, but the athlete walks out of shot and back mid-set.
Clip _leaves(
  String name,
  String exercise,
  Conditions c,
  Pose Function(double q) pose,
) {
  final plan = const RepPlan(6, 2400);
  return render(
    name,
    exercise,
    _seed++,
    c,
    durationMs: plan.durationMs,
    poseAt: (ms) => pose(plan.depth(ms)),
    truthAt: plan.truth,
    // Gone for a little under one rep, from the rest before rep 3.
    confidenceAt: (ms) => ms > 9300 && ms < 9300 + 600 ? 0.1 : 1,
  );
}

/// Phone flat on the floor: only the face, growing as it comes closer and
/// lost entirely at the bottom.
Clip _floor(
  String name,
  Conditions c, {
  double travel = 0.6,
  bool counts = true,
}) {
  final plan = const RepPlan(6, 2400);
  double fraction(int ms) => 1 - travel * plan.depth(ms);
  return render(
    name,
    'floorPushup',
    _seed++,
    c,
    durationMs: plan.durationMs,
    poseAt: (ms) {
      final half = 0.08 / fraction(ms);
      return <int, V>{
        0: (lat: 0, fwd: 0, up: 0.45),
        2: (lat: half, fwd: 0, up: 0.50),
        5: (lat: -half, fwd: 0, up: 0.50),
      };
    },
    truthAt: (ms) => counts ? plan.truth(ms) : 0,
    confidenceAt: (ms) => fraction(ms) < 0.5 ? 0.1 : 1,
  );
}

List<Clip> buildSyntheticCorpus() {
  _seed = 1000;
  final clips = <Clip>[];

  // --- Squat: every camera position a phone on a shelf can end up in.
  for (final (view, yaw) in [
    ('side', 90.0),
    ('diagonal', 45.0),
    ('front', 0.0),
  ]) {
    clips
      ..add(_set('squat_${view}_clean', 'squat', _at(_clean, yaw), squat))
      ..add(_set('squat_${view}_noisy', 'squat', _at(_noisy, yaw), squat))
      ..add(_set('squat_${view}_dark', 'squat', _at(_dark, yaw), squat));
  }
  clips
    // Bottoms at ~105 degrees and never quite locks out.
    ..add(
      _set(
        'squat_side_shallow',
        'squat',
        _at(_noisy, 90),
        squat,
        lo: 0.12,
        hi: 0.78,
      ),
    )
    ..add(
      _set(
        'squat_diagonal_shallow',
        'squat',
        _at(_noisy, 45),
        squat,
        lo: 0.12,
        hi: 0.78,
      ),
    )
    ..add(
      _set('squat_side_slow', 'squat', _at(_noisy, 90), squat, periodMs: 4500),
    )
    ..add(
      _set('squat_side_quick', 'squat', _at(_noisy, 90), squat, periodMs: 1500),
    )
    ..add(
      _set('squat_side_far_hidden', 'squat', _at(_noisy, 90, far: 0.4), squat),
    )
    ..add(_leaves('squat_side_leaves_frame', 'squat', _at(_noisy, 90), squat))
    ..add(_fidget('squat_neg_standing', 'squat', _at(_dark, 45), squat))
    ..add(
      _set(
        'squat_neg_half_reps',
        'squat',
        _at(_noisy, 90),
        squat,
        hi: 0.4,
        counts: false,
      ),
    )
    ..add(
      _set(
        'squat_neg_doing_jacks',
        'squat',
        _noisy,
        jack,
        periodMs: 1000,
        counts: false,
      ),
    );

  // --- Jumping jack: front-on is the only sensible view; allow some turn.
  clips
    ..add(_set('jack_front_clean', 'jumpingJack', _clean, jack, periodMs: 1000))
    ..add(_set('jack_front_noisy', 'jumpingJack', _noisy, jack, periodMs: 1000))
    ..add(_set('jack_front_dark', 'jumpingJack', _dark, jack, periodMs: 1000))
    ..add(
      _set(
        'jack_turned_noisy',
        'jumpingJack',
        _at(_noisy, 25),
        jack,
        periodMs: 1000,
      ),
    )
    ..add(_set('jack_front_quick', 'jumpingJack', _noisy, jack, periodMs: 750))
    ..add(_set('jack_front_slow', 'jumpingJack', _noisy, jack, periodMs: 1800))
    // Arms reach about 130 degrees rather than fully overhead.
    ..add(
      _set(
        'jack_front_lazy_arms',
        'jumpingJack',
        _noisy,
        (q) => jack(q, armQ: 0.8),
        periodMs: 1000,
      ),
    )
    ..add(_leaves('jack_front_leaves_frame', 'jumpingJack', _noisy, jack))
    ..add(_fidget('jack_neg_standing', 'jumpingJack', _dark, jack))
    ..add(
      _set(
        'jack_neg_half_arms',
        'jumpingJack',
        _noisy,
        (q) => jack(q, armQ: 0.35),
        periodMs: 1000,
        counts: false,
      ),
    )
    ..add(
      _set(
        'jack_neg_doing_squats',
        'jumpingJack',
        _noisy,
        squat,
        counts: false,
      ),
    );

  // --- Pushups, at the enforced side-on placement.
  final variants = <(String, String, Pose Function(double))>[
    ('pushup', 'pushup', pushup),
    ('knee', 'kneePushup', (q) => pushup(q, onKnees: true)),
    ('incline', 'inclinePushup', (q) => pushup(q, handUp: 0.25)),
  ];
  for (final (tag, exercise, pose) in variants) {
    clips
      ..add(_set('${tag}_side_clean', exercise, _at(_clean, 90), pose))
      ..add(_set('${tag}_side_noisy', exercise, _at(_noisy, 90), pose))
      ..add(_set('${tag}_side_dark', exercise, _at(_dark, 90), pose))
      ..add(
        _set(
          '${tag}_side_far_hidden',
          exercise,
          _at(_noisy, 90, far: 0.3),
          pose,
        ),
      )
      ..add(_set('${tag}_angled_noisy', exercise, _at(_noisy, 68), pose))
      ..add(
        _set(
          '${tag}_side_shallow',
          exercise,
          _at(_noisy, 90),
          pose,
          lo: 0.05,
          hi: 0.8,
        ),
      )
      // Elbow angle is steep near lockout: this sway is already 20 degrees.
      ..add(
        _fidget('${tag}_neg_plank', exercise, _at(_dark, 90), pose, sway: 0.05),
      )
      ..add(
        _set(
          '${tag}_neg_half_reps',
          exercise,
          _at(_noisy, 90),
          pose,
          // Elbows to about 125 degrees: half the range of a real rep.
          hi: 0.25,
          counts: false,
        ),
      );
  }

  // --- Floor pushup: face over a phone lying flat.
  clips
    ..add(_floor('floor_clean', _clean))
    ..add(_floor('floor_noisy', _noisy))
    ..add(_floor('floor_dark', _dark))
    ..add(_floor('floor_neg_nodding', _noisy, travel: 0.2, counts: false));

  return clips;
}
