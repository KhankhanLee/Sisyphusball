import 'package:sisyphus_core/sisyphus_core.dart';
import 'package:test/test.dart';

void main() {
  test('the same seed builds the same mountain', () {
    final a = Mountain(42)..ensure(300);
    final b = Mountain(42)..ensure(300);
    expect(a.obstacles.length, b.obstacles.length);
    for (var i = 0; i < a.obstacles.length; i++) {
      final (x, y) = (a.obstacles[i], b.obstacles[i]);
      expect(x.y, y.y);
      expect(x.runtimeType, y.runtimeType);
      for (final t in [0.0, 3.7, 11.2]) {
        for (final bx in [0.1, 0.5, 0.9]) {
          expect(x.hits(t, x.y, bx), y.hits(t, y.y, bx));
        }
      }
    }
  });

  test('rng stays within [0, 1)', () {
    final r = Rng(defaultSeed);
    for (var i = 0; i < 10000; i++) {
      final x = r.next();
      expect(x >= 0 && x < 1, isTrue);
    }
  });

  test('rocks stay inside the path', () {
    final m = Mountain()..ensure(500);
    for (final r in m.obstacles.whereType<Rock>()) {
      for (var t = 0.0; t < 20; t += 0.37) {
        final x = r.xAt(t);
        expect(x - r.width / 2, greaterThanOrEqualTo(-1e-9));
        expect(x + r.width / 2, lessThanOrEqualTo(1 + 1e-9));
      }
    }
  });

  test('score rises linearly, one point per meter, and never faster than maxUp',
      () {
    final c = Climber(_EmptyMountain());
    var total = 0;
    for (var i = 0; i < 600; i++) {
      final ev = c.step(1 / 60, pushing: true);
      expect(ev.gained, inInclusiveRange(0, 1));
      total += ev.gained;
    }
    expect(total, c.score);
    expect(c.score, c.max.floor());
    expect(c.score, lessThanOrEqualTo((c.t * maxPointsPerSecond).ceil()));
  });

  test('releasing lets the stone roll back without losing points, but it costs will', () {
    final c = Climber(_EmptyMountain());
    for (var i = 0; i < 120; i++) {
      c.step(1 / 60, pushing: true);
    }
    final score = c.score;
    expect(c.will, 1);
    for (var i = 0; i < 60; i++) {
      c.step(1 / 60, pushing: false);
    }
    expect(c.state, ClimbState.climbing);
    expect(c.score, greaterThanOrEqualTo(score)); // momentum may add a meter
    expect(c.score, c.max.floor());
    expect(c.will, lessThan(1 - Will.idleDrain * 0.9), reason: 'a second of waiting');
  });

  test('waiting too long wears the will out: the stone rolls to the bottom', () {
    final c = Climber(_EmptyMountain());
    for (var i = 0; i < 120; i++) {
      c.step(1 / 60, pushing: true);
    }
    final score = c.score;
    var gaveUp = false;
    for (var i = 0; i < 60 * 30 && c.state != ClimbState.over; i++) {
      gaveUp |= c.step(1 / 60, pushing: false).gaveUp;
    }
    expect(gaveUp, isTrue);
    expect(c.gaveUp, isTrue);
    expect(c.state, ClimbState.over);
    expect(c.score, greaterThanOrEqualTo(score), reason: 'the record stays');
  });

  test('will is not spent before the first push, and new height restores it', () {
    final c = Climber(_EmptyMountain());
    for (var i = 0; i < 600; i++) {
      c.step(1 / 60, pushing: false);
    }
    expect(c.will, 1, reason: 'standing at the foot before starting');
    c.step(1 / 60, pushing: true);
    for (var i = 0; i < 120; i++) {
      c.step(1 / 60, pushing: false);
    }
    final low = c.will;
    expect(low, lessThan(1));
    for (var i = 0; i < 180; i++) {
      c.step(1 / 60, pushing: true);
    }
    expect(c.will, greaterThan(low));
  });

  test('hitting a rock sends the stone all the way to the bottom', () {
    final c = Climber(_WallMountain(6));
    var crashed = false;
    var over = false;
    for (var i = 0; i < 2000 && !over; i++) {
      final ev = c.step(1 / 60, pushing: true);
      crashed |= ev.crashed;
      over |= ev.over;
    }
    expect(crashed, isTrue);
    expect(over, isTrue);
    expect(c.y, 0);
    expect(c.score, greaterThan(0));
    expect(c.figureY, greaterThan(0), reason: 'Sisyphus stays where it slipped');
  });

  test('a careful player gets through the warm-up on the real mountain', () {
    expect(carefulClimb(Mountain()), greaterThanOrEqualTo(warmUpHeight));
  });

  test('steering moves across the path no faster than maxSide, and not into the walls', () {
    final c = Climber(_EmptyMountain())..steerTo(-5);
    expect(c.targetX, closeTo(Climber.minX, 1 / Climber.steerSteps)); // whole steering steps
    expect(c.targetX, greaterThanOrEqualTo(Climber.minX));
    c.step(0.1, pushing: true);
    expect(0.5 - c.x, closeTo(Phys.maxSide / laneWidth * 0.1, 1e-9));
    for (var i = 0; i < 120; i++) {
      c.step(1 / 60, pushing: true);
    }
    expect(c.x, c.targetX);
    c.steerTo(5);
    for (var i = 0; i < 240; i++) {
      c.step(1 / 60, pushing: true);
    }
    expect(c.x, c.targetX);
    expect(c.x, lessThanOrEqualTo(Climber.maxX));
  });

  test('a rock in the middle of the path can be passed by steering around it', () {
    Climber climb({required bool steer}) {
      final c = Climber(_PillarMountain(6));
      if (steer) c.steerTo(0.1);
      for (var i = 0; i < 300 && c.state == ClimbState.climbing; i++) {
        c.step(1 / 60, pushing: true);
      }
      return c;
    }

    expect(climb(steer: false).state, isNot(ClimbState.climbing), reason: 'straight up hits it');
    final dodged = climb(steer: true);
    expect(dodged.state, ClimbState.climbing);
    expect(dodged.y, greaterThan(8));
  });

  test('above the warm-up the mountain also has gates, some of them sliding', () {
    final m = Mountain()..ensure(1000);
    final gates = m.obstacles.whereType<Gate>().toList();
    expect(gates, isNotEmpty);
    expect(gates.every((g) => g.y >= gateHeight), isTrue);
    expect(gates.where((g) => g.speed > 0).every((g) => g.y >= slidingGateHeight), isTrue);
    expect(gates.where((g) => g.speed > 0), isNotEmpty);
    for (final g in gates) {
      for (var t = 0.0; t < 20; t += 0.53) {
        final x = g.gapAt(t);
        expect(x - g.gap / 2, greaterThanOrEqualTo(-1e-9));
        expect(x + g.gap / 2, lessThanOrEqualTo(1 + 1e-9));
      }
    }
  });

  test('the warm-up is the same rocks as before gates existed', () {
    final rocks = (Mountain(7)..ensure(warmUpHeight)).obstacles.where((o) => o.y < warmUpHeight);
    expect(rocks.every((o) => o is Rock), isTrue);
  });

  test('a gate stops a stone pushed straight up, unless it is steered into the opening', () {
    Climber climb(double steerTo) {
      final c = Climber(_GateMountain(6, const Gate(y: 6, gap: 0.3, phase: 0.2)))..steerTo(steerTo);
      for (var i = 0; i < 300 && c.state == ClimbState.climbing; i++) {
        c.step(1 / 60, pushing: true);
      }
      return c;
    }

    final gate = const Gate(y: 6, gap: 0.3, phase: 0.2);
    expect(gate.gapAt(0), closeTo(0.15 + 0.2 * 0.7, 1e-9));
    expect(climb(0.5).state, isNot(ClimbState.climbing), reason: 'the opening is off to the left');
    final through = climb(gate.gapAt(0));
    expect(through.state, ClimbState.climbing);
    expect(through.y, greaterThan(8));
  });

  test('a sliding gate moves its opening over time', () {
    const g = Gate(y: 10, gap: 0.3, phase: 0, speed: 0.1);
    expect(g.gapAt(0), closeTo(0.15, 1e-9));
    expect(g.gapAt(3), greaterThan(g.gapAt(0)));
    expect(g.hits(0, 10, 0.15), isFalse);
    expect(g.hits(0, 10, 0.8), isTrue);
    expect(g.hits(0, 12, 0.8), isFalse, reason: 'not at its height');
  });

  test('weeks start on Monday 00:00 UTC and each has its own mountain', () {
    final monday = DateTime.utc(2026, 11, 30);
    final week = weekOf(monday);
    expect(weekOf(monday.subtract(const Duration(milliseconds: 1))), week - 1);
    expect(weekOf(DateTime.utc(2026, 12, 6, 23, 59)), week);
    expect(weekStart(week), monday);
    expect(weekStart(week).weekday, DateTime.monday);
    expect(weeklySeed(defaultSeed, week), weeklySeed(defaultSeed, week));
    expect(weeklySeed(defaultSeed, week), isNot(weeklySeed(defaultSeed, week + 1)));
    expect(weeklySeed(defaultSeed, week), greaterThan(0));
  });

  test('every week\'s warm-up can be climbed with care', () {
    final week = weekOf(DateTime.utc(2026, 12, 1));
    for (var w = week; w < week + 12; w++) {
      expect(carefulClimb(Mountain(weeklySeed(defaultSeed, w))), greaterThanOrEqualTo(warmUpHeight),
          reason: 'week $w');
    }
  });

  test('tiers', () {
    expect(tierFor(0).name, 'Pebble at the Bottom');
    expect(tierFor(99).min, 50);
    expect(tierFor(100000).name, 'Happy Sisyphus');
    expect(nextTier(0)!.min, 10);
    expect(nextTier(800), isNull);
  });
}

class _EmptyMountain extends Mountain {
  @override
  void ensure(double height) {}
}

/// A rock as wide as the path at [height]: it cannot be passed.
class _WallMountain extends Mountain {
  _WallMountain(double height) {
    obstacles.add(Rock(y: height, width: 1, speed: 0, phase: 0, dir: 1));
  }

  @override
  void ensure(double height) {}
}

/// A still rock, 30% of the path wide, right in the middle at [height].
class _PillarMountain extends Mountain {
  _PillarMountain(double height) {
    obstacles.add(Rock(y: height, width: 0.3, speed: 0, phase: 0.5, dir: 1));
  }

  @override
  void ensure(double height) {}
}

/// A single [gate] at [height].
class _GateMountain extends Mountain {
  _GateMountain(double height, Gate gate) {
    obstacles.add(gate);
  }

  @override
  void ensure(double height) {}
}
