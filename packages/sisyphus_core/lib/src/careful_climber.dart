import 'game.dart';

/// A cautious player: steers towards the opening of the next gate, and
/// pushes only while everything near the stone stays clear of it for the
/// next [look] seconds (checked frame by frame), otherwise lets it slide.
///
/// Returns the score reached when the stone first falls, [maxSeconds] pass,
/// or [stopAt] meters are reached. Used to make sure every mountain can be
/// climbed through its warm-up without any skill at dodging.
int carefulClimb(Mountain m, {double look = 0.6, double maxSeconds = 600, double stopAt = double.infinity}) {
  const dt = 1 / 60;
  final c = Climber(m);
  var elapsed = 0.0;
  while (c.state == ClimbState.climbing && elapsed < maxSeconds && c.score < stopAt) {
    Gate? gate;
    for (final o in m.inRange(c.y, c.y + 4)) {
      if (o is Gate) {
        gate = o;
        break;
      }
    }
    c.steerTo(gate?.gapAt(c.t + look) ?? 0.5);
    var clear = true;
    for (final o in m.inRange(c.y - 1, c.y + 3)) {
      for (var k = 0; k <= look * 60 && clear; k++) {
        final ahead = k * dt;
        final y = (c.y + c.v * ahead + 0.5 * Phys.pushAcc * ahead * ahead).clamp(c.y, c.y + Phys.maxUp * ahead);
        if (o.hits(c.t + ahead, y, c.x)) clear = false;
      }
    }
    c.step(dt, pushing: clear);
    elapsed += dt;
  }
  return c.score;
}
