import 'dart:math';

/// A damped spring for the look of things, never the climb: [value] chases
/// [target] and, when underdamped, overshoots it and settles, which is what
/// makes a motion read as elastic. A [kick] sets it moving on its own, like
/// a blow (anticipation, impact).
class Spring {
  Spring({required this.stiffness, required this.damping, double value = 0})
      : value = value,
        target = value;

  /// Pull towards the target per unit of distance (1/s²).
  final double stiffness;

  /// Resistance per unit of speed (1/s). Below 2·√stiffness it overshoots.
  final double damping;

  double value, target, velocity = 0;

  void kick(double impulse) => velocity += impulse;

  /// Jumps to [to] and stops there.
  void snap(double to) {
    value = target = to;
    velocity = 0;
  }

  /// Moves by [dt] seconds, in small steps so a slow frame stays stable.
  void step(double dt) {
    var left = min(dt, 0.1);
    while (left > 0) {
      final h = min(left, 1 / 240);
      velocity += (stiffness * (target - value) - damping * velocity) * h;
      value += velocity * h;
      left -= h;
    }
  }
}
