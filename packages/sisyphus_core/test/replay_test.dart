import 'dart:math';

import 'package:sisyphus_core/sisyphus_core.dart';
import 'package:test/test.dart';

/// Plays a climb with jittery, human-like input and records it.
(Climber, InputLog) playAndRecord(Mountain m, int seed) {
  final rnd = Random(seed);
  final c = Climber(m);
  final log = InputLog();
  var pushing = true;
  var aim = 0.5;
  while (c.state != ClimbState.over && log.frames < maxFrames) {
    if (rnd.nextDouble() < 0.03) pushing = !pushing;
    aim = (aim + (rnd.nextDouble() - 0.5) * 0.02).clamp(0.0, 1.0);
    c.steerTo(aim);
    log.add(pushing: pushing, targetX: c.targetX);
    c.step(frameTime, pushing: pushing);
  }
  return (c, log);
}

void main() {
  test('steering snaps to whole steps that survive a round trip', () {
    final c = Climber(Mountain())..steerTo(0.123456);
    expect(c.targetX * Climber.steerSteps, c.targetX * Climber.steerSteps.roundToDouble());
    expect(Climber.steerStep(c.targetX) / Climber.steerSteps, c.targetX);
    c.steerTo(-3);
    expect(c.targetX, greaterThanOrEqualTo(Climber.minX));
    c.steerTo(double.nan);
    expect(c.targetX, 0.5);
  });

  test('a recorded climb replays to exactly the same end', () {
    for (var seed = 0; seed < 20; seed++) {
      final (played, log) = playAndRecord(Mountain(), seed);
      final json = log.toJson();
      final again = replay(Mountain(), frames: json['frames'], inputs: json['inputs']);
      expect(again.score, played.score, reason: 'seed $seed');
      expect(again.y, played.y);
      expect(again.max, played.max);
      expect(again.state, ClimbState.over);
    }
  });

  test('changing a single input changes the outcome; a claimed score must be earned', () {
    final (played, log) = playAndRecord(Mountain(), 3);
    final forged = [...log.changes];
    for (var i = 1; i < forged.length; i += 3) {
      forged[i] = 1; // never let go
    }
    final again = replay(Mountain(), frames: log.frames, inputs: forged);
    expect((again.score, again.state), isNot((played.score, ClimbState.over)));
  });

  test('a careful climber recorded and replayed through the gates', () {
    final m = Mountain(weeklySeed(defaultSeed, weekOf(DateTime.utc(2026, 12, 1))));
    final log = InputLog();
    final c = Climber(m);
    // The same careful strategy as carefulClimb, but recorded.
    while (c.state == ClimbState.climbing && log.frames < 60 * 300) {
      Gate? gate;
      for (final o in m.inRange(c.y, c.y + 4)) {
        if (o is Gate) {
          gate = o;
          break;
        }
      }
      c.steerTo(gate?.gapAt(c.t + 0.6) ?? 0.5);
      var clear = true;
      for (final o in m.inRange(c.y - 1, c.y + 3)) {
        for (var k = 0; k <= 36 && clear; k++) {
          final ahead = k * frameTime;
          final y = (c.y + c.v * ahead + 0.5 * Phys.pushAcc * ahead * ahead).clamp(c.y, c.y + Phys.maxUp * ahead);
          if (o.hits(c.t + ahead, y, c.x)) clear = false;
        }
      }
      log.add(pushing: clear, targetX: c.targetX);
      c.step(frameTime, pushing: clear);
    }
    final seed = weeklySeed(defaultSeed, weekOf(DateTime.utc(2026, 12, 1)));
    final again = replay(Mountain(seed), frames: log.frames, inputs: log.changes);
    expect(again.score, c.score);
    expect(again.score, greaterThanOrEqualTo(warmUpHeight));
  });

  test('malformed records are refused', () {
    final m = Mountain();
    expect(() => replay(m, frames: -1, inputs: []), throwsA(isA<ReplayError>()));
    expect(() => replay(m, frames: maxFrames + 1, inputs: []), throwsA(isA<ReplayError>()));
    expect(() => replay(m, frames: 10, inputs: [0, 1]), throwsA(isA<ReplayError>()));
    expect(() => replay(m, frames: 10, inputs: [0, 2, 512]), throwsA(isA<ReplayError>()));
    expect(() => replay(m, frames: 10, inputs: [0, 1, 512, 0, 0, 512]), throwsA(isA<ReplayError>()));
    expect(() => replay(m, frames: 10, inputs: [11, 1, 512]), throwsA(isA<ReplayError>()));
    expect(() => replay(m, frames: 10, inputs: [0, 1, 'x']), throwsA(isA<ReplayError>()));
    expect(() => replay(m, frames: 10, inputs: 'nope'), throwsA(isA<ReplayError>()));
    expect(replay(m, frames: 120, inputs: [0, 1, 512]).score, greaterThan(0));
  });

  test('a ghost plays a record back frame by frame to the same end', () {
    final (played, log) = playAndRecord(Mountain(), 7);
    final ghost = ReplayClimber(Mountain(), log.changes);
    for (var f = 0; f < log.frames; f++) {
      ghost.step();
    }
    expect(ghost.climber.score, played.score);
    expect(ghost.climber.y, played.y);
    expect(ghost.climber.state, ClimbState.over);
  });
}
