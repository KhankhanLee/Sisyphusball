import 'package:sisyphus_core/sisyphus_core.dart';
import 'package:test/test.dart';

void main() {
  test('a version 1 mountain is exactly what it always was; version 2 keeps the warm-up', () {
    for (final seed in [1, 42, defaultSeed]) {
      final v1 = Mountain(seed)..ensure(300);
      final v2 = Mountain(seed, 2)..ensure(300);
      expect(v1.scree, isEmpty);
      expect(v1.obstacles.whereType<Rockfall>(), isEmpty);
      final warmV1 = v1.obstacles.where((o) => o.y < screeHeight).map((o) => o.y).toList();
      final warmV2 = v2.obstacles.where((o) => o.y < screeHeight).map((o) => o.y).toList();
      expect(warmV2, warmV1);
    }
  });

  test('version 2 has scree from 70 m and rockfalls from 100 m', () {
    final m = Mountain(defaultSeed, 2)..ensure(1000);
    final falls = m.obstacles.whereType<Rockfall>().toList();
    expect(falls, isNotEmpty);
    expect(falls.every((f) => f.y - Rockfall.span / 2 >= rockfallHeight), isTrue);
    expect(m.scree, isNotEmpty);
    expect(m.scree.every((s) => s.$1 >= screeHeight && s.$2 > s.$1), isTrue);
    for (var i = 1; i < m.obstacles.length; i++) {
      expect(m.obstacles[i].y, greaterThanOrEqualTo(m.obstacles[i - 1].y), reason: 'kept in order');
    }
  });

  test('a rockfall drops down its column and rests; aside from the column it misses', () {
    const f = Rockfall(y: 50, x: 0.3, period: 3, phase: 0);
    expect(f.rockAt(0), 50 + Rockfall.span / 2);
    expect(f.rockAt(3 * Rockfall.airborne * 0.5), closeTo(50, 1e-9));
    expect(f.rockAt(3 * 0.8), isNull, reason: 'the quiet part of the cycle');
    final t = 3 * Rockfall.airborne * 0.5; // the rock is at 50 m
    expect(f.hits(t, 50, 0.3), isTrue);
    expect(f.hits(t, 50, 0.7), isFalse);
    expect(f.hits(3 * 0.8, 50, 0.3), isFalse);
    // reached from below by a climber, through inRange
    final m = _One(f);
    expect(m.inRange(47, 47.5), contains(f));
  });

  test('scree halves the push: the same seconds of pushing climb less', () {
    double climb(Mountain m) {
      final c = Climber(m)..y = 10;
      for (var i = 0; i < 60; i++) {
        c.step(frameTime, pushing: true);
      }
      return c.y - 10;
    }

    final firm = climb(_Scree(null));
    final loose = climb(_Scree((9, 30)));
    expect(loose, lessThan(firm * 0.7));
  });

  test('every version 2 week starts climbable, and replays exactly', () {
    final w = weekOf(DateTime.utc(2026, 12, 14));
    for (var week = w; week < w + 3; week++) {
      final seed = weeklySeed(defaultSeed, week, version: 2);
      expect(carefulClimb(Mountain(seed, 2), stopAt: warmUpHeight), greaterThanOrEqualTo(warmUpHeight));
    }
    final seed = weeklySeed(defaultSeed, w, version: 2);
    final m = Mountain(seed, 2);
    final c = Climber(m);
    final log = InputLog();
    while (c.state != ClimbState.over && log.frames < 60 * 200) {
      final push = (log.frames ~/ 90) % 3 != 2;
      log.add(pushing: push, targetX: c.targetX);
      c.step(frameTime, pushing: push);
    }
    final again = replay(Mountain(seed, 2), frames: log.frames, inputs: log.changes);
    expect(again.score, c.score);
  });
}

class _One extends Mountain {
  _One(Obstacle o) : super(1, 2) {
    obstacles.add(o);
  }

  @override
  void ensure(double height) {}
}

class _Scree extends Mountain {
  _Scree((double, double)? band) : super(1, 2) {
    if (band != null) scree.add(band);
  }

  @override
  void ensure(double height) {}
}
