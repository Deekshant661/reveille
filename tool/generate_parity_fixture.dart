// Generates test/fixtures/rep_parity.json — the contract all three rep-engine
// implementations run against.
//
//   dart run tool/generate_parity_fixture.dart
//
// The fixture stores **raw landmark coordinates**, not joint angles. That is
// the whole point. If it stored angles, a Kotlin or Swift port with broken
// angle maths would still pass, because it would never be asked to compute one.
// Storing coordinates exercises the full chain — angle maths, thresholds,
// hysteresis, timing gates, confidence gating — on every port.
//
// P2-7 and P3-5 must produce byte-identical rep counts and hint sequences from
// this file. Any divergence is a port bug; the instruction in the build plan is
// explicit that the fixture is not to be adjusted to make a port pass.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:reveille/domain/rep/exercise_profile.dart';
import 'package:reveille/domain/rep/joint_angle.dart';
import 'package:reveille/domain/rep/rep_state_machine.dart';

import 'corpus/scenarios.dart';

/// One frame, possibly repeated to stand in for a run of identical samples.
class Frame {
  Frame(this.timestampMs, this.landmarks, {this.repeat = 1, this.stepMs = 33});

  final int timestampMs;
  final List<List<double>> landmarks;

  /// How many consecutive frames this represents. Calibration needs ~50
  /// identical frames; writing them out individually would make the file
  /// enormous and no more informative.
  final int repeat;

  /// Timestamp increment between repeats.
  final int stepMs;

  Map<String, Object?> toJson() => <String, Object?>{
    't': timestampMs,
    if (repeat != 1) 'repeat': repeat,
    if (repeat != 1) 'stepMs': stepMs,
    'landmarks': landmarks,
  };
}

class ParityCase {
  ParityCase({
    required this.name,
    required this.exercise,
    required this.frames,
    required this.expectedReps,
    required this.expectedHints,
    required this.why,
    this.repTarget = 20,
  });

  /// Calibration emits `get_into_position` on every frame until it completes.
  /// Because [expectedHints] records hint *changes* rather than every frame,
  /// that whole run collapses to one entry — prepended here so no case has to
  /// remember it.
  List<String> get fullExpectedHints => <String>[
    if (frames.isNotEmpty && (frames.first.repeat > 1)) 'get_into_position',
    ...expectedHints,
  ];

  final String name;
  final String exercise;
  final int repTarget;
  final List<Frame> frames;

  /// What the author of the case believed should happen. Kept as a statement
  /// of intent and printed against the engine's answer on every regeneration;
  /// what the fixture *stores* is the reference engine's answer, below.
  final int expectedReps;
  final List<String> expectedHints;
  final String why;

  int referenceReps = 0;
  List<String> referenceHints = <String>[];

  /// Runs the Dart reference engine over the case exactly as a port's parity
  /// test does. The fixture is a cross-language contract — "do what the
  /// reference does, to the bit" — so the reference is where its expected
  /// values come from. Whether the reference is *right* is the job of the
  /// behaviour tests and the replay harness, not of this file.
  void runReference() {
    final machine = RepStateMachine(
      profile: ExerciseProfile.of(ExerciseType.fromWire(exercise)),
      repTarget: repTarget,
    )..begin();
    referenceHints = <String>[];
    for (final frame in frames) {
      final landmarks = <Landmark>[
        for (final l in frame.landmarks)
          Landmark(x: l[0], y: l[1], confidence: l[2]),
      ];
      for (var i = 0; i < frame.repeat; i++) {
        final hint = machine
            .process(
              PoseFrame(
                landmarks: landmarks,
                timestampMs: frame.timestampMs + i * frame.stepMs,
              ),
            )
            ?.hint;
        if (hint != null &&
            (referenceHints.isEmpty || referenceHints.last != hint)) {
          referenceHints.add(hint);
        }
      }
    }
    referenceReps = machine.reps;
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'name': name,
    'why': why,
    'exercise': exercise,
    'repTarget': repTarget,
    'frames': frames.map((f) => f.toJson()).toList(),
    'expectedReps': referenceReps,
    'expectedHints': referenceHints,
  };
}

// Landmark indices, matching the 33-point BlazePose / ML Kit topology.
const int nose = 0;
const int lShoulder = 11;
const int rShoulder = 12;
const int lElbow = 13;
const int rElbow = 14;
const int lWrist = 15;
const int rWrist = 16;
const int lHip = 23;
const int rHip = 24;
const int lKnee = 25;
const int rKnee = 26;
const int lAnkle = 27;
const int rAnkle = 28;
const int landmarkCount = 33;

List<List<double>> _blank(double confidence) => List<List<double>>.generate(
  landmarkCount,
  (_) => <double>[0.5, 0.5, confidence],
);

double _r(double v) => double.parse(v.toStringAsFixed(6));

/// A standing/squatting body whose hip–knee–ankle angle is [kneeAngle].
///
/// y grows downward, so the hip sits at `knee + 0.1 * (sin θ, cos θ)`.
List<List<double>> squatPose(double kneeAngle, {double confidence = 1.0}) {
  final marks = _blank(confidence);
  const kneeX = 0.5;
  const kneeY = 0.5;
  final rad = kneeAngle * math.pi / 180.0;

  final hip = <double>[
    _r(kneeX + 0.1 * math.sin(rad)),
    _r(kneeY + 0.1 * math.cos(rad)),
    confidence,
  ];
  final shoulder = <double>[hip[0], _r(hip[1] - 0.2), confidence];

  marks[lHip] = hip;
  marks[rHip] = hip;
  marks[lKnee] = <double>[kneeX, kneeY, 1];
  marks[rKnee] = <double>[kneeX, kneeY, 1];
  marks[lAnkle] = <double>[kneeX, kneeY + 0.1, 1];
  marks[rAnkle] = <double>[kneeX, kneeY + 0.1, 1];
  marks[lShoulder] = shoulder;
  marks[rShoulder] = shoulder;
  marks[nose] = <double>[shoulder[0], _r(shoulder[1] - 0.1), confidence];
  return marks;
}

/// A squat pose with the torso deliberately folded forward at the hip.
List<List<double>> squatPoseFoldedTorso(double kneeAngle) {
  final marks = squatPose(kneeAngle);
  final hip = marks[lHip];
  // Shoulder pushed out horizontally past the knee: a good-morning, not a squat.
  final folded = <double>[_r(hip[0] - 0.25), _r(hip[1] - 0.02), 1];
  marks[lShoulder] = folded;
  marks[rShoulder] = folded;
  return marks;
}

/// Shoulder abduction angle for a jumping jack.
List<List<double>> jackPose(
  double abduction, {
  double confidence = 1.0,
  bool? feetApart,
}) {
  final marks = _blank(confidence);
  const shX = 0.5;
  const shY = 0.35;
  final rad = abduction * math.pi / 180.0;

  // Hip below the shoulder; wrist rotated up from the hip direction.
  marks[lShoulder] = <double>[shX - 0.06, shY, confidence];
  marks[rShoulder] = <double>[shX + 0.06, shY, confidence];
  marks[lHip] = <double>[shX - 0.05, shY + 0.3, confidence];
  marks[rHip] = <double>[shX + 0.05, shY + 0.3, confidence];

  final wristL = <double>[
    _r(shX - 0.06 - 0.3 * math.sin(rad)),
    _r(shY + 0.3 * math.cos(rad)),
    confidence,
  ];
  final wristR = <double>[
    _r(shX + 0.06 + 0.3 * math.sin(rad)),
    _r(shY + 0.3 * math.cos(rad)),
    confidence,
  ];
  marks[lWrist] = wristL;
  marks[rWrist] = wristR;
  marks[lElbow] = <double>[
    _r((marks[lShoulder][0] + wristL[0]) / 2),
    _r((marks[lShoulder][1] + wristL[1]) / 2),
    confidence,
  ];
  marks[rElbow] = <double>[
    _r((marks[rShoulder][0] + wristR[0]) / 2),
    _r((marks[rShoulder][1] + wristR[1]) / 2),
    confidence,
  ];

  // Feet normally track the arms, but can be overridden to build the half-rep
  // cases: an arms-only jack passes the primary gate and would count without
  // the form check catching it.
  final spread = (feetApart ?? abduction > 90) ? 0.12 : 0.02;
  marks[lAnkle] = <double>[_r(shX - spread), 0.95, confidence];
  marks[rAnkle] = <double>[_r(shX + spread), 0.95, confidence];
  marks[nose] = <double>[shX, _r(shY - 0.08), confidence];
  return marks;
}

/// A prone pushup body seen from the side, with elbow flexion [elbowAngle]
/// and the shoulder displaced downward by [shoulderDrop] normalised units.
List<List<double>> pushupPose(
  double elbowAngle, {
  double shoulderDrop = 0,
  double bodyLine = 180,
  double confidence = 1.0,
  double farSideConfidence = 0.2,
}) {
  final marks = _blank(farSideConfidence);

  const shX = 0.35;
  final shY = 0.45 + shoulderDrop;
  final elbowRad = elbowAngle * math.pi / 180.0;
  final lineRad = bodyLine * math.pi / 180.0;

  final shoulder = <double>[shX, _r(shY), confidence];
  // Wrist below the shoulder; elbow placed so shoulder-elbow-wrist opens to
  // the requested angle.
  final wrist = <double>[shX, _r(shY + 0.25), confidence];
  final elbow = <double>[
    _r(shX - 0.13 * math.sin(elbowRad / 2)),
    _r(shY + 0.125),
    confidence,
  ];

  final hip = <double>[_r(shX + 0.25), _r(shY + 0.03), confidence];
  final knee = <double>[
    _r(hip[0] + 0.22 * math.cos(math.pi - lineRad)),
    _r(hip[1] - 0.22 * math.sin(math.pi - lineRad) * -1),
    confidence,
  ];

  marks[lShoulder] = shoulder;
  marks[lElbow] = elbow;
  marks[lWrist] = wrist;
  marks[lHip] = hip;
  marks[lKnee] = knee;
  marks[lAnkle] = <double>[_r(knee[0] + 0.2), knee[1], confidence];
  marks[nose] = <double>[_r(shX - 0.08), _r(shY - 0.02), confidence];
  return marks;
}

void main() {
  const standing = 170.0;
  const deep = 90.0;
  const shallow = 130.0;

  Frame calibration(List<List<double>> pose) =>
      Frame(0, pose, repeat: 50, stepMs: 33);

  final cases = <ParityCase>[
    // ---------------------------------------------------------- happy path
    ParityCase(
      name: 'squat: single clean rep',
      exercise: 'squat',
      why: 'the baseline every port must agree on',
      frames: <Frame>[
        calibration(squatPose(standing)),
        Frame(2000, squatPose(deep)),
        Frame(3200, squatPose(standing)),
      ],
      expectedReps: 1,
      expectedHints: <String>[],
    ),
    ParityCase(
      name: 'squat: twenty clean reps',
      exercise: 'squat',
      why: 'no accumulated drift across a real set',
      frames: <Frame>[
        calibration(squatPose(standing)),
        for (var i = 0; i < 20; i++) ...<Frame>[
          Frame(2000 + i * 2500, squatPose(deep)),
          Frame(3200 + i * 2500, squatPose(standing)),
        ],
      ],
      expectedReps: 20,
      expectedHints: <String>[],
    ),

    // -------------------------------------------------------- adversarial
    ParityCase(
      name: 'squat: threshold jitter must not double count',
      exercise: 'squat',
      why: 'a port without hysteresis counts this as three reps',
      frames: <Frame>[
        calibration(squatPose(standing)),
        Frame(2000, squatPose(deep)),
        Frame(2100, squatPose(101)),
        Frame(2200, squatPose(99)),
        Frame(2300, squatPose(101)),
        Frame(2400, squatPose(99)),
        Frame(3400, squatPose(standing)),
      ],
      expectedReps: 1,
      expectedHints: <String>[],
    ),
    ParityCase(
      name: 'squat: jitter at the up gate must not double count',
      exercise: 'squat',
      why: 'coming up is one event however noisy the samples',
      frames: <Frame>[
        calibration(squatPose(standing)),
        Frame(2000, squatPose(deep)),
        Frame(3200, squatPose(standing)),
        Frame(3300, squatPose(159)),
        Frame(3400, squatPose(standing)),
        Frame(3500, squatPose(159)),
        Frame(3600, squatPose(standing)),
      ],
      expectedReps: 1,
      expectedHints: <String>[],
    ),
    ParityCase(
      name: 'squat: shallow rep emits not_deep_enough',
      exercise: 'squat',
      why: 'a port that stays silent here leaves the user with no feedback',
      frames: <Frame>[
        calibration(squatPose(standing)),
        Frame(2000, squatPose(shallow)),
        Frame(3500, squatPose(standing)),
      ],
      expectedReps: 0,
      expectedHints: <String>['not_deep_enough'],
    ),
    ParityCase(
      name: 'squat: too-fast rep emits too_fast',
      exercise: 'squat',
      why: 'the minRepMs gate, on the reject side',
      frames: <Frame>[
        calibration(squatPose(standing)),
        Frame(2000, squatPose(deep)),
        Frame(2300, squatPose(standing)),
      ],
      expectedReps: 0,
      expectedHints: <String>['too_fast'],
    ),
    ParityCase(
      name: 'squat: rep exactly at minRepMs counts',
      exercise: 'squat',
      why:
          'the same gate on the accept side — an off-by-one port fails one '
          'of this pair and passes the other',
      frames: <Frame>[
        calibration(squatPose(standing)),
        Frame(2000, squatPose(deep)),
        Frame(2700, squatPose(standing)),
      ],
      expectedReps: 1,
      expectedHints: <String>[],
    ),
    ParityCase(
      name: 'squat: stall at the bottom emits too_slow',
      exercise: 'squat',
      why: 'a 30-second rep is someone standing still',
      frames: <Frame>[
        calibration(squatPose(standing)),
        Frame(2000, squatPose(deep)),
        Frame(32000, squatPose(deep)),
      ],
      expectedReps: 0,
      expectedHints: <String>['too_slow'],
    ),
    ParityCase(
      name: 'squat: stall then a clean rep still counts the clean one',
      exercise: 'squat',
      why: 'a stall resets without poisoning the set',
      frames: <Frame>[
        calibration(squatPose(standing)),
        Frame(2000, squatPose(deep)),
        Frame(32000, squatPose(deep)),
        Frame(34000, squatPose(deep)),
        Frame(35200, squatPose(standing)),
      ],
      expectedReps: 1,
      expectedHints: <String>['too_slow'],
    ),
    ParityCase(
      name: 'squat: tracking dropout mid-descent invalidates the rep',
      exercise: 'squat',
      why:
          'confidence gating — a port that ignores it counts a rep it '
          'could not see',
      frames: <Frame>[
        calibration(squatPose(standing)),
        Frame(2000, squatPose(deep)),
        Frame(2100, squatPose(deep, confidence: 0.1)),
        Frame(3400, squatPose(standing)),
      ],
      expectedReps: 0,
      expectedHints: <String>['out_of_frame'],
    ),
    ParityCase(
      name: 'squat: dropout then a clean rep recovers',
      exercise: 'squat',
      why: 'a dropout must not be permanent',
      frames: <Frame>[
        calibration(squatPose(standing)),
        Frame(2000, squatPose(deep)),
        Frame(2100, squatPose(deep, confidence: 0.1)),
        Frame(3400, squatPose(standing)),
        Frame(4000, squatPose(deep)),
        Frame(5200, squatPose(standing)),
      ],
      expectedReps: 1,
      expectedHints: <String>['out_of_frame'],
    ),
    ParityCase(
      name: 'squat: an empty frame emits no_person, not out_of_frame',
      exercise: 'squat',
      why: 'two different hints for two different situations',
      frames: <Frame>[
        calibration(squatPose(standing)),
        Frame(2000, squatPose(standing, confidence: 0.01)),
      ],
      expectedReps: 0,
      expectedHints: <String>['no_person'],
    ),
    ParityCase(
      name: 'squat: confidence exactly at the floor is trusted',
      exercise: 'squat',
      why: 'the floor is inclusive; an exclusive port rejects a valid rep',
      frames: <Frame>[
        calibration(squatPose(standing)),
        Frame(2000, squatPose(deep, confidence: 0.5)),
        Frame(3200, squatPose(standing, confidence: 0.5)),
      ],
      expectedReps: 1,
      expectedHints: <String>[],
    ),
    ParityCase(
      name: 'squat: folded torso emits back_not_straight',
      exercise: 'squat',
      why: 'the secondary form joint, on the reject side',
      frames: <Frame>[
        calibration(squatPose(standing)),
        Frame(2000, squatPoseFoldedTorso(deep)),
        Frame(3200, squatPose(standing)),
      ],
      expectedReps: 0,
      expectedHints: <String>['back_not_straight'],
    ),
    ParityCase(
      name: 'squat: standing still emits nothing at all',
      exercise: 'squat',
      why: 'a chatty port that nags an idle user fails here',
      frames: <Frame>[
        calibration(squatPose(standing)),
        Frame(2000, squatPose(standing)),
        Frame(9000, squatPose(standing)),
        Frame(20000, squatPose(standing)),
      ],
      expectedReps: 0,
      expectedHints: <String>[],
    ),
    ParityCase(
      name: 'squat: reps past the target are ignored',
      exercise: 'squat',
      why: 'the machine stops at the target',
      repTarget: 3,
      frames: <Frame>[
        calibration(squatPose(standing)),
        for (var i = 0; i < 6; i++) ...<Frame>[
          Frame(2000 + i * 2500, squatPose(deep)),
          Frame(3200 + i * 2500, squatPose(standing)),
        ],
      ],
      expectedReps: 3,
      expectedHints: <String>[],
    ),
    ParityCase(
      name: 'squat: mixed set counts only the good reps',
      exercise: 'squat',
      why: 'the realistic case — a tiring athlete producing a mix',
      frames: <Frame>[
        calibration(squatPose(standing)),
        Frame(2000, squatPose(deep)),
        Frame(3200, squatPose(standing)),
        Frame(4000, squatPose(shallow)),
        Frame(5000, squatPose(standing)),
        Frame(6000, squatPose(deep)),
        Frame(7200, squatPose(standing)),
        Frame(8000, squatPose(deep)),
        Frame(8300, squatPose(standing)),
      ],
      expectedReps: 2,
      expectedHints: <String>['not_deep_enough', 'too_fast'],
    ),

    // ---------------------------------------------- threshold discrimination
    //
    // These exist because a deliberate corruption test showed the fixture
    // could not tell a downThreshold of 100 from one of 110: every case sat
    // far enough from the gate that moving it changed nothing. A fixture that
    // cannot detect a drifted threshold cannot protect a port from one.
    ParityCase(
      name: 'squat: one degree past the down threshold counts',
      exercise: 'squat',
      why:
          'pins downThreshold from below. Not the exact boundary value: '
          'coordinates are rounded to six decimals in this file, so an angle '
          'of exactly 100 reconstructs as 100.0000003 and lands on the wrong '
          'side of a >= test. One degree clear is tight enough to matter and '
          'robust to the rounding.',
      frames: <Frame>[
        calibration(squatPose(standing)),
        Frame(2000, squatPose(99)),
        Frame(3200, squatPose(standing)),
      ],
      expectedReps: 1,
      expectedHints: <String>[],
    ),
    ParityCase(
      name: 'squat: one degree short of the down threshold does not',
      exercise: 'squat',
      why: 'pins downThreshold from above; the pair brackets it exactly',
      frames: <Frame>[
        calibration(squatPose(standing)),
        Frame(2000, squatPose(101)),
        Frame(3200, squatPose(standing)),
      ],
      expectedReps: 0,
      expectedHints: <String>['not_deep_enough'],
    ),
    ParityCase(
      name: 'squat: one degree short of the up threshold does not complete',
      exercise: 'squat',
      why:
          'pins upThreshold. The timings are chosen so a port that treats '
          '159 as "up" reports too_fast and zero reps instead of one clean '
          'rep — a difference in both count and hint, not just in when.',
      frames: <Frame>[
        calibration(squatPose(standing)),
        Frame(2000, squatPose(deep)),
        Frame(2500, squatPose(159)),
        Frame(2800, squatPose(standing)),
      ],
      expectedReps: 1,
      expectedHints: <String>[],
    ),

    // ------------------------------------------------------- jumping jacks
    //
    // Note for the ports: a jumping jack's REST position (arms at sides) is
    // the profile's *down* gate, unlike a squat where rest is the up gate. So
    // calibrating at rest leaves the machine already in the down phase, and
    // the first arms-overhead after calibration legitimately completes a rep.
    // That is correct behaviour, not an artefact — a port that "fixes" it will
    // fail these cases.
    ParityCase(
      name: 'jumpingJack: first arms-up after calibration counts',
      exercise: 'jumpingJack',
      why: 'rest is the down gate for jacks; the ports must agree on that',
      frames: <Frame>[
        Frame(0, jackPose(20), repeat: 50, stepMs: 33),
        Frame(2000, jackPose(160)),
      ],
      expectedReps: 1,
      expectedHints: <String>[],
    ),
    ParityCase(
      name: 'jumpingJack: two clean reps',
      exercise: 'jumpingJack',
      why: 'the jack path uses a different primary joint from the squat',
      frames: <Frame>[
        Frame(0, jackPose(20), repeat: 50, stepMs: 33),
        Frame(2000, jackPose(160)),
        Frame(2600, jackPose(20)),
        Frame(3200, jackPose(160)),
      ],
      expectedReps: 2,
      expectedHints: <String>[],
    ),
    ParityCase(
      name: 'jumpingJack: a too-fast rep is rejected',
      exercise: 'jumpingJack',
      why: 'the jack profile has its own minRepMs, shorter than the squat',
      frames: <Frame>[
        Frame(0, jackPose(20), repeat: 50, stepMs: 33),
        Frame(2000, jackPose(160)),
        Frame(2500, jackPose(20)),
        Frame(2700, jackPose(160)),
      ],
      expectedReps: 1,
      expectedHints: <String>['too_fast'],
    ),
    ParityCase(
      name: 'jumpingJack: an arms-only jack is flagged feet_not_apart',
      exercise: 'jumpingJack',
      why:
          'abduction is the primary gate, so this passes it — the form check '
          'is the only thing standing between a half rep and a counted rep',
      frames: <Frame>[
        Frame(0, jackPose(20), repeat: 50, stepMs: 33),
        Frame(2000, jackPose(160, feetApart: false)),
      ],
      expectedReps: 0,
      expectedHints: <String>['feet_not_apart'],
    ),
    ParityCase(
      name: 'jumpingJack: a feet-only jack is flagged arms_not_up',
      exercise: 'jumpingJack',
      why: 'the opposite half rep',
      frames: <Frame>[
        Frame(0, jackPose(20), repeat: 50, stepMs: 33),
        Frame(2000, jackPose(20, feetApart: true)),
      ],
      expectedReps: 0,
      expectedHints: <String>['arms_not_up'],
    ),
    ParityCase(
      name: 'jumpingJack: at rest, neither half moving, says nothing',
      exercise: 'jumpingJack',
      why:
          'both halves "failing" is someone standing ready — a port that '
          'nags here fires on every frame between reps',
      frames: <Frame>[
        Frame(0, jackPose(20), repeat: 50, stepMs: 33),
        Frame(2000, jackPose(20)),
        Frame(4000, jackPose(20)),
      ],
      expectedReps: 0,
      expectedHints: <String>[],
    ),
    ParityCase(
      name: 'jumpingJack: dropout invalidates the rep in progress',
      exercise: 'jumpingJack',
      why: 'confidence gating applies on every exercise',
      frames: <Frame>[
        Frame(0, jackPose(20), repeat: 50, stepMs: 33),
        Frame(2000, jackPose(160)),
        Frame(2500, jackPose(20)),
        Frame(2600, jackPose(20, confidence: 0.1)),
        Frame(3400, jackPose(160)),
      ],
      expectedReps: 1,
      expectedHints: <String>['out_of_frame'],
    ),
  ];

  // Held poses. The engine now ignores anything that lasts a frame or two —
  // that is the point of the grace window and the fault hold — so the cases
  // that prove a fault or a loss still bites have to hold it.
  List<Frame> held(int fromMs, List<List<double>> pose, int forMs) => <Frame>[
    Frame(fromMs, pose, repeat: forMs ~/ 33),
  ];
  cases.addAll(<ParityCase>[
    ParityCase(
      name: 'squat: held fold is back_not_straight and voids the rep',
      exercise: 'squat',
      why: 'a sustained form fault must still void the rep',
      frames: <Frame>[
        calibration(squatPose(standing)),
        ...held(1700, squatPoseFoldedTorso(deep), 900),
        ...held(2600, squatPose(standing), 600),
      ],
      expectedReps: 0,
      expectedHints: <String>['back_not_straight'],
    ),
    ParityCase(
      name: 'squat: sustained dropout mid-descent invalidates the rep',
      exercise: 'squat',
      why: 'past the grace window, a rep nobody saw the bottom of is void',
      frames: <Frame>[
        calibration(squatPose(standing)),
        ...held(1700, squatPose(deep), 500),
        ...held(2200, squatPose(deep, confidence: 0.2), 900),
        ...held(3100, squatPose(standing), 600),
      ],
      expectedReps: 0,
      expectedHints: <String>['out_of_frame'],
    ),
    ParityCase(
      name: 'squat: brief dropout mid-descent is ridden through',
      exercise: 'squat',
      why: 'the grace window: two lost frames must not cost a rep',
      frames: <Frame>[
        calibration(squatPose(standing)),
        ...held(1700, squatPose(deep), 500),
        ...held(2200, squatPose(deep, confidence: 0.2), 70),
        ...held(2270, squatPose(deep), 300),
        ...held(2570, squatPose(standing), 600),
      ],
      expectedReps: 1,
      expectedHints: <String>[],
    ),
    ParityCase(
      name: 'squat: a bounce quicker than any real rep is too-fast',
      exercise: 'squat',
      why: 'the timing floor, measured over the whole rep',
      frames: <Frame>[
        calibration(squatPose(standing)),
        ...held(1700, squatPose(deep), 300),
        ...held(2000, squatPose(standing), 600),
      ],
      expectedReps: 0,
      expectedHints: <String>['too_fast'],
    ),
    ParityCase(
      name: 'squat: an empty room is no_person',
      exercise: 'squat',
      why: 'no_person and out_of_frame are different instructions',
      frames: <Frame>[
        calibration(squatPose(standing)),
        ...held(1700, squatPose(standing, confidence: 0), 900),
      ],
      expectedReps: 0,
      expectedHints: <String>['no_person'],
    ),
    ParityCase(
      name: 'jumpingJack: three held jacks count on the way down',
      exercise: 'jumpingJack',
      why: 'a jack rests arms-down and counts when the arms return',
      frames: <Frame>[
        calibration(jackPose(20)),
        for (var i = 0; i < 3; i++) ...<Frame>[
          ...held(1700 + i * 900, jackPose(160), 450),
          ...held(2150 + i * 900, jackPose(20), 450),
        ],
      ],
      expectedReps: 3,
      expectedHints: <String>[],
    ),
  ]);

  // Dense, noisy sequences. The hand-built cases above jump between a few
  // poses; these move continuously with jitter and dropouts, so a port whose
  // smoothing or cycle detection differs in any bit drifts and is caught.
  final corpus = buildSyntheticCorpus();
  for (final name in <String>[
    'squat_diagonal_dark',
    'squat_front_noisy',
    'jack_front_dark',
    'pushup_side_noisy',
    'knee_side_dark',
    'incline_side_far_hidden',
    'floor_noisy',
  ]) {
    final clip = corpus.firstWhere((c) => c.name == name);
    cases.add(
      ParityCase(
        name: 'dense: $name',
        exercise: clip.exercise,
        why: 'continuous noisy motion; smoothing must match to the bit',
        frames: <Frame>[
          for (final s in clip.samples.take(140))
            Frame(s['t']! as int, <List<double>>[
              for (var i = 0; i < landmarkCount; i++)
                (s['lm']! as List<double>).sublist(i * 3, i * 3 + 3),
            ]),
        ],
        expectedReps: -1,
        expectedHints: <String>[],
      ),
    );
  }

  for (final c in cases) {
    c.runReference();
    if (c.expectedReps < 0) continue;
    final sameHints =
        c.fullExpectedHints.join(',') == c.referenceHints.join(',');
    if (c.referenceReps != c.expectedReps || !sameHints) {
      stdout.writeln(
        'INTENT DIFFERS  ${c.name}\n'
        '    intended ${c.expectedReps} ${c.fullExpectedHints}\n'
        '    engine   ${c.referenceReps} ${c.referenceHints}',
      );
    }
  }

  final json = <String, Object?>{
    'version': 1,
    'generator': 'tool/generate_parity_fixture.dart',
    'note':
        'Landmark coordinates, NOT joint angles. A port with broken angle '
        'maths must fail this fixture, which it would not if angles were '
        'supplied. Frames with "repeat" stand for that many consecutive '
        'identical samples, each "stepMs" apart. expectedHints records hint '
        'CHANGES: collapse consecutive identical hints before comparing, and '
        'ignore frames that emit no hint. That matches how a hint is actually '
        'consumed — it is the currently displayed state, not a log — and keeps '
        'the contract independent of frame rate. Divergence from '
        'expectedReps/expectedHints is a port bug: fix the port, not this '
        'file.',
    'landmarkCount': landmarkCount,
    'landmarkFormat': <String>['x', 'y', 'confidence'],
    'cases': cases.map((c) => c.toJson()).toList(),
  };

  final file = File('test/fixtures/rep_parity.json');
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(json)}\n',
  );

  stdout.writeln(
    'Wrote ${file.path}: ${cases.length} cases, '
    '${(file.lengthSync() / 1024).toStringAsFixed(1)} KB',
  );
}
