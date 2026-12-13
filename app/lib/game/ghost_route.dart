import 'package:sisyphus_core/sisyphus_core.dart';

/// The line the week's best climber took up the mountain: for every
/// [step] meters of height, where across the path their stone was the first
/// time it got that high. Drawn ahead of the player, it shows how they got
/// past the rocks and gates still to come, so the ghost is something to
/// learn from and not only someone to beat. The rocks and gates move, so
/// the line alone is not enough: it also keeps where they held back and
/// let something pass ([waits]), the timing that got them through.
///
/// Worked out once, by replaying their climb in full; nothing here touches
/// the player's own climb.
class GhostRoute {
  GhostRoute._(this.xs, this.waits);

  /// Replays [inputs] for [frames] frames on [mountain].
  factory GhostRoute.trace(Mountain mountain, List<int> inputs, int frames) {
    final replay = ReplayClimber(mountain, inputs);
    final c = replay.climber;
    final xs = <double>[c.x], reached = <double>[0];
    for (var f = 0; f < frames && c.state != ClimbState.over; f++) {
      replay.step();
      while (c.max >= xs.length * step) {
        xs.add(c.x);
        reached.add(c.t);
      }
    }
    final waits = <(double, double)>[
      for (var i = 1; i + 1 < reached.length; i++)
        if (reached[i + 1] - reached[i] >= waitWorthShowing) (i * step, reached[i + 1] - reached[i]),
    ];
    return GhostRoute._(xs, waits);
  }

  static const double step = 0.5; // meters between points

  /// A pause shorter than this is just the climb; longer, a choice.
  static const double waitWorthShowing = 0.7; // seconds

  /// Where they waited before going on: (height, seconds), lowest first.
  final List<(double, double)> waits;

  /// Across-the-path positions (0..1), one per [step] of height from 0.
  final List<double> xs;

  /// How high the route goes.
  double get top => (xs.length - 1) * step;

  /// Where the route crosses height [y], between its points; null above [top]
  /// or below the foot.
  double? xAt(double y) {
    if (y < 0 || y > top) return null;
    final i = y / step;
    final a = i.floor();
    if (a >= xs.length - 1) return xs.last;
    final f = i - a;
    return xs[a] + (xs[a + 1] - xs[a]) * f;
  }
}
