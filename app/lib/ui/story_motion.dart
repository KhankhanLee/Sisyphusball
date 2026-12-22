/// How story portraits move: breathing while they stand, a small reaction
/// when they start to speak, and the gestures a chapter asks for (`@hop`).
///
/// Everything here is a pure function of time, so a pose can be computed
/// (and tested) for any moment. Distances are fractions of the portrait's
/// height, angles are radians, and a figure turns towards the middle of the
/// screen when [facing] is 1 for the left figure and -1 for the right one.
library;

import 'dart:math' as math;

import 'package:flutter/physics.dart';

import '../story/story_script.dart' show Motion;

/// What someone does on their own at the start of each of their lines.
enum Reaction { bob, nod, lean, shift, still }

/// The way a person carries themselves.
class Bearing {
  const Bearing({
    this.breath = 4.0,
    this.depth = 0.010,
    this.sway = 0.3,
    this.reaction = Reaction.bob,
    this.bounce = 1,
  });

  /// Seconds per breath, and how much the figure rises with it.
  final double breath, depth;

  /// How far they rock from side to side while they stand, in degrees.
  final double sway;

  final Reaction reaction;

  /// How springy their hops are.
  final double bounce;

  static const people = {
    'seorin': Bearing(breath: 4.5, depth: 0.010, sway: 0.3, reaction: Reaction.nod),
    'sea': Bearing(breath: 3.8, depth: 0.008, sway: 0, reaction: Reaction.lean),
    'gravel': Bearing(breath: 5.0, depth: 0.013, sway: 0.2, reaction: Reaction.shift, bounce: 0.7),
    'pip': Bearing(breath: 2.6, depth: 0.012, sway: 0.6, reaction: Reaction.bob, bounce: 1.6),
    'bram': Bearing(breath: 6.0, depth: 0.007, sway: 0, reaction: Reaction.still, bounce: 0.5),
  };

  static Bearing of(String person) => people[person] ?? const Bearing();
}

/// Where a figure is, relative to standing still.
class Pose {
  const Pose({this.dx = 0, this.dy = 0, this.angle = 0, this.sx = 1, this.sy = 1});

  /// Sideways and upwards (negative) shift, as fractions of the figure's height.
  final double dx, dy;

  /// Clockwise turn about the feet, in radians.
  final double angle;

  /// Stretch about the feet: sy > 1 is taller.
  final double sx, sy;

  static const rest = Pose();

  @override
  String toString() => 'Pose(dx: $dx, dy: $dy, angle: $angle, sx: $sx, sy: $sy)';
}

const _deg = math.pi / 180;

/// A kick on a damped spring: rises from 0 to a peak of 1, falls back,
/// overshoots a little below 0 and settles. [stiffness] sets how quick it is
/// and [ratio] how much it rings.
double pulse(double t, {double stiffness = 230, double ratio = 0.35}) {
  if (t <= 0 || t > 2.5) return 0;
  final (spring, peak) = _springs[(stiffness, ratio)] ??= () {
    final s = _spring(stiffness, ratio);
    return (s, _peakOf(s));
  }();
  return spring.x(t) / peak;
}

final _springs = <(double, double), (SpringSimulation, double)>{};

SpringSimulation _spring(double stiffness, double ratio) =>
    SpringSimulation(SpringDescription.withDampingRatio(mass: 1, stiffness: stiffness, ratio: ratio), 0, 0, 1);

double _peakOf(SpringSimulation s) {
  var peak = 0.0;
  for (var t = 0.0; t < 1; t += 0.002) {
    peak = math.max(peak, s.x(t));
  }
  return peak;
}

/// The pose of someone with [bearing] at [time] seconds. [motion] started
/// [since] seconds ago. [slump] (0..1) is how far they have sunk.
Pose poseAt(
  Bearing bearing, {
  required double time,
  required double facing,
  double phase = 0,
  Motion? motion,
  double since = 0,
  double slump = 0,
}) {
  // Standing: breathing lifts the chest a little; some rock gently.
  final breath = (1 - math.cos(2 * math.pi * time / bearing.breath + phase)) / 2;
  var sy = 1 + bearing.depth * breath;
  var sx = 1 - bearing.depth * 0.3 * breath;
  var angle = bearing.sway * _deg * math.sin(2 * math.pi * time / (bearing.breath * 1.7) + phase);
  var dx = 0.0, dy = 0.0;

  // A bounce lifts them; landing (the spring's overshoot) squashes them
  // instead of pushing their feet through the floor.
  void bob(double height, double t, {double stiffness = 230}) {
    final p = pulse(t, stiffness: stiffness);
    if (p > 0) {
      dy -= height * p;
    } else {
      sy += height * 0.6 * p;
      sx -= height * 0.3 * p;
    }
  }

  final t = since;
  switch (motion) {
    case null:
      break;
    case Motion.speak:
      switch (bearing.reaction) {
        case Reaction.bob:
          bob(0.012 * bearing.bounce, t);
        case Reaction.nod:
          final p = pulse(t, stiffness: 160, ratio: 0.45);
          angle += facing * 1.2 * _deg * p;
          sy -= 0.008 * math.max(p, 0);
        case Reaction.lean:
          angle += facing * 1.6 * _deg * pulse(t, stiffness: 90, ratio: 0.6);
        case Reaction.shift:
          dx += facing * 0.012 * pulse(t, stiffness: 110, ratio: 0.55);
          sy -= 0.006 * math.max(pulse(t, stiffness: 110, ratio: 0.55), 0);
        case Reaction.still:
          bob(0.004, t);
      }
    case Motion.hop:
      bob(0.04 * bearing.bounce, t, stiffness: 180);
      bob(0.028 * bearing.bounce, t - 0.42, stiffness: 180);
    case Motion.shake:
      if (t < 0.8) dx += 0.018 * math.exp(-t / 0.22) * math.sin(2 * math.pi * 10 * t);
    case Motion.nod:
      final p = pulse(t, stiffness: 140, ratio: 0.45);
      angle += facing * 2.5 * _deg * p;
      sy -= 0.018 * math.max(p, 0);
    case Motion.sink:
      break; // held through [slump]
  }
  sy -= 0.03 * slump;
  angle += facing * 0.8 * _deg * slump;
  return Pose(dx: dx, dy: dy, angle: angle, sx: sx, sy: sy);
}

/// Spreads people's breathing out so two of them never breathe in step.
double phaseOf(String person) => person.codeUnits.fold(0, (a, c) => a * 31 + c) % 628 / 100;
