// Pure game logic. World units are meters; height grows upward and every
// meter climbed is exactly one point.

/// Physics of the stone.
abstract final class Phys {
  /// Upward acceleration while the player pushes (m/s²).
  static const double pushAcc = 13;

  /// The slope pulls the stone back down once released (m/s²).
  static const double gravity = 9;

  /// Fastest possible climb (m/s).
  static const double maxUp = 4.5;

  /// Fastest roll back while still in control (m/s).
  static const double maxDown = 7;

  /// Acceleration of the final tumble to the bottom (m/s²).
  static const double fallAcc = 28;

  /// Fastest the stone can be steered across the path (m/s).
  static const double maxSide = 8;
}

/// The will to keep pushing, from 1 (full) to 0 (the hands let go).
///
/// Waiting is never free: while nobody pushes, will drains, and faster for
/// every meter the stone slides back. Only new height restores it. When it
/// runs out, the stone rolls all the way down, as on a crash.
abstract final class Will {
  /// Lost per second while not pushing (once the stone has left the ground).
  static const double idleDrain = 0.1;

  /// Lost per meter the stone slides back down.
  static const double slideDrain = 0.05;

  /// Gained for each new meter (point) reached.
  static const double perMeter = 0.08;
}

/// The server rejects any score that would need a faster climb than this.
const double maxPointsPerSecond = Phys.maxUp;

const double laneWidth = 9; // width of the mountain path (m)
const double ballRadius = 0.45; // stone radius (m)
const double rockThickness = 0.7; // vertical size of a sweeping rock (m)
const double safeBase = 6; // the first meters never have rocks

/// Rocks are gentler (narrower, slower, further apart) until this height.
const double warmUpHeight = 60;

const int defaultSeed = 0x51515;

/// xorshift32. Only shifts, xors and masks on values below 2^32, so it yields
/// the same sequence on the Dart VM (server, tests) and on the web.
class Rng {
  Rng(int seed) : _s = (seed & 0xffffffff) == 0 ? 0x9e3779b9 : seed & 0xffffffff;

  int _s;

  double next() {
    var x = _s;
    x ^= (x << 13) & 0xffffffff;
    x ^= x >> 17;
    x ^= (x << 5) & 0xffffffff;
    _s = x & 0xffffffff;
    return _s / 4294967296;
  }
}

/// Anything on the path that sends the stone back down when touched.
abstract interface class Obstacle {
  /// Height (m).
  double get y;

  /// Whether the stone at height [ballY] and across-path position [ballX]
  /// (0..1, 0.5 is the middle) touches this obstacle at time [t].
  bool hits(double t, double ballY, [double ballX = 0.5]);
}

/// Position (0..1) of the centre of something [width] wide that bounces wall
/// to wall at [speed] path widths per second.
double _bounce(double width, double speed, double phase, int dir, double t) {
  final travel = (1 - width).clamp(0.01, 1.0);
  var u = (phase + dir * speed * t / travel) % 2;
  if (u < 0) u += 2;
  final tri = u < 1 ? u : 2 - u;
  return width / 2 + tri * travel;
}

/// How far across the path (as a fraction) the stone reaches from its
/// centre for collisions: a little forgiving.
const double _reach = (ballRadius / laneWidth) * 0.85;

/// A rock that sweeps across the path at a fixed height.
class Rock implements Obstacle {
  const Rock({
    required this.y,
    required this.width,
    required this.speed,
    required this.phase,
    required this.dir,
  });

  @override
  final double y; // height (m)
  final double width; // fraction of the path width
  final double speed; // path widths per second
  final double phase; // 0..2 starting point of the bounce
  final int dir; // 1 or -1

  /// Horizontal center (0..1) at time [t]; it bounces wall to wall.
  double xAt(double t) => _bounce(width, speed, phase, dir, t);

  @override
  bool hits(double t, double ballY, [double ballX = 0.5]) {
    if ((ballY - y).abs() >= ballRadius + rockThickness / 2) return false;
    return (xAt(t) - ballX).abs() < width / 2 + _reach;
  }
}

/// A wall across the whole path with one opening the stone must be steered
/// through. With a [speed] the opening slides from side to side.
class Gate implements Obstacle {
  const Gate({required this.y, required this.gap, required this.phase, this.speed = 0, this.dir = 1});

  @override
  final double y; // height (m)
  final double gap; // width of the opening, fraction of the path
  final double phase; // 0..2 where the opening starts
  final double speed; // path widths per second; 0 for a still gate
  final int dir; // 1 or -1

  /// Centre (0..1) of the opening at time [t].
  double gapAt(double t) => _bounce(gap, speed, phase, dir, t);

  @override
  bool hits(double t, double ballY, [double ballX = 0.5]) {
    if ((ballY - y).abs() >= ballRadius + rockThickness / 2) return false;
    return (gapAt(t) - ballX).abs() > gap / 2 - _reach;
  }
}

/// Rock that tumbles down the path in one column, again and again: it falls
/// through [span] meters around [y], then the column is quiet for a while.
/// Seen coming (dust trickles first), it is passed by steering aside.
class Rockfall implements Obstacle {
  const Rockfall({required this.y, required this.x, required this.period, required this.phase});

  @override
  final double y; // the middle of the stretch it falls through (m)
  final double x; // the column, 0..1 across the path
  final double period; // seconds per fall, quiet time included
  final double phase; // 0..1

  static const double span = 7; // meters it falls through
  static const double radius = 0.42; // of the falling rock (m)
  static const double airborne = 0.55; // part of each period spent falling

  /// Where in its cycle the column is at [t] (0..1).
  double cycle(double t) {
    final u = (t / period + phase) % 1;
    return u < 0 ? u + 1 : u;
  }

  /// Height of the falling rock at [t], or null while the column is quiet.
  double? rockAt(double t) {
    final u = cycle(t);
    return u >= airborne ? null : y + span / 2 - (u / airborne) * span;
  }

  @override
  bool hits(double t, double ballY, [double ballX = 0.5]) {
    final r = rockAt(t);
    if (r == null || (r - ballY).abs() >= ballRadius + radius) return false;
    return (x - ballX).abs() < radius / laneWidth + _reach;
  }
}

/// The newest kind of mountain. Version 1 has rocks and walls; version 2
/// adds [Rockfall]s (from [rockfallHeight]) and stretches of loose scree
/// that halve the push (from [screeHeight]). A week's mountain keeps the
/// version it started with, so rankings and ghosts stay comparable.
const int latestMountainVersion = 2;
const double rockfallHeight = 100, screeHeight = 70;

/// How much of the push survives on scree.
const double screePush = 0.55;

/// Gates appear above this height; sliding ones above [slidingGateHeight].
const double gateHeight = warmUpHeight;
const double slidingGateHeight = 120;

/// The same seed yields the same mountain for every player, so the ranking
/// compares the same climb. Obstacles are generated lazily as the stone
/// rises: sweeping rocks everywhere, gates once the warm-up is over.
class Mountain {
  Mountain([int seed = defaultSeed, this.version = 1]) : _rng = Rng(seed);

  /// See [latestMountainVersion].
  final int version;
  final Rng _rng;
  final List<Obstacle> obstacles = [];

  /// Stretches of loose scree (from, to), lowest first.
  final List<(double, double)> scree = [];
  double _top = safeBase;

  /// How far an obstacle reaches above or below its own height: only a
  /// [Rockfall] (version 2) reaches beyond it.
  double get _extent => version >= 2 ? Rockfall.span / 2 : 0;

  /// How much of a push moves the stone at height [y] (1 on firm rock).
  double pushAt(double y) {
    ensure(y + 1);
    for (final (from, to) in scree) {
      if (y < from) break;
      if (y <= to) return screePush;
    }
    return 1;
  }

  void ensure(double height) {
    while (_top < height) {
      _generate();
    }
  }

  void _generate() {
    final y = _top;
    final difficulty = (y / 120).clamp(0.0, 1.8);
    final ease = (y / warmUpHeight).clamp(0.0, 1.0); // 0 at the foot, 1 once warmed up
    // Version 2 draws its extra rolls only there, so a version 1 mountain
    // (and every warm-up) is exactly what it always was.
    if (version >= 2 && y >= screeHeight && _rng.next() < 0.1) {
      scree.add((y + 1, y + 5 + _rng.next() * 3));
    }
    if (version >= 2 && y >= rockfallHeight && _rng.next() < 0.16) {
      obstacles.add(Rockfall(
        y: y + Rockfall.span / 2,
        x: 0.15 + _rng.next() * 0.7,
        period: 2.4 + _rng.next() * 1.6,
        phase: _rng.next(),
      ));
      _top += Rockfall.span + 2;
      return;
    }
    // The warm-up draws nothing extra from the rng, so its rocks never change.
    if (y >= gateHeight) {
      final roll = _rng.next();
      final sliding = y >= slidingGateHeight && roll < 0.12;
      if (sliding || roll < 0.2) {
        obstacles.add(Gate(
          y: y,
          gap: 0.34 - 0.04 * (difficulty / 1.8) + _rng.next() * 0.06,
          phase: _rng.next() * 2,
          speed: sliding ? 0.08 + _rng.next() * 0.06 * (1 + difficulty) : 0,
          dir: _rng.next() < 0.5 ? 1 : -1,
        ));
        _top += 6 + _rng.next() * 2; // room to steer before and after
        return;
      }
    }
    obstacles.add(Rock(
      y: y,
      width: 0.16 + 0.06 * ease + _rng.next() * (0.12 + 0.06 * ease),
      speed: (0.18 + 0.04 * ease + _rng.next() * (0.12 + 0.08 * ease)) * (1 + difficulty),
      phase: _rng.next() * 2,
      dir: _rng.next() < 0.5 ? 1 : -1,
    ));
    _top += (5.5 - y / 80).clamp(2.2, 5.5) + (1 - ease) * 1.5 + _rng.next() * 2.5;
  }

  /// Obstacles that reach into [lo, hi] (by their height, or, for a
  /// [Rockfall], the stretch it falls through).
  Iterable<Obstacle> inRange(double lo, double hi) sync* {
    ensure(hi + 1 + _extent);
    lo -= _extent;
    hi += _extent;
    final rocks = obstacles;
    var a = 0, b = rocks.length;
    while (a < b) {
      final mid = (a + b) >> 1;
      if (rocks[mid].y < lo) {
        a = mid + 1;
      } else {
        b = mid;
      }
    }
    for (var i = a; i < rocks.length && rocks[i].y <= hi; i++) {
      yield rocks[i];
    }
  }
}

enum ClimbState { climbing, falling, over }

/// What happened during one [Climber.step].
class StepEvents {
  int gained = 0;
  bool crashed = false;
  bool over = false;

  /// The will ran out this step (the stone now falls, as after a crash).
  bool gaveUp = false;
}

/// One stone and the person pushing it. Pushing moves it up the path;
/// steering moves it across, never faster than [Phys.maxSide].
class Climber {
  Climber(this.mountain);

  final Mountain mountain;

  double y = 0; // height of the stone (m)
  double v = 0; // vertical velocity (m/s)
  double max = 0; // highest point of this climb
  int score = 0; // floor(max): +1 per meter, never anything else
  double t = 0; // time since the climb started (s)
  double rotation = 0; // for drawing the rolling stone
  double figureY = 0; // where Sisyphus stands; stays put when the stone slips
  double x = 0.5; // across the path: 0 left wall, 1 right wall
  double targetX = 0.5; // where the player is steering to
  double will = 1; // see [Will]; 0 means the hands let go
  bool gaveUp = false; // the climb ended because the will ran out
  ClimbState state = ClimbState.climbing;

  /// How close to a wall the stone's centre can get.
  static const double minX = ballRadius / laneWidth, maxX = 1 - minX;

  void reset() {
    y = v = max = t = rotation = figureY = 0;
    x = targetX = 0.5;
    will = 1;
    gaveUp = false;
    score = 0;
    state = ClimbState.climbing;
  }

  /// Steering is in steps of 1/[steerSteps] of the path, so a recorded
  /// climb replays exactly.
  static const int steerSteps = 1024;
  static final int _minStep = (minX * steerSteps).ceil(), _maxStep = (maxX * steerSteps).floor();

  /// Steers towards [x] across the path (kept off the walls).
  void steerTo(double x) => targetX = steerStep(x) / steerSteps;

  /// [x] as a whole number of steering steps, kept off the walls.
  static int steerStep(double x) => x.isNaN ? steerSteps ~/ 2 : (x * steerSteps).round().clamp(_minStep, _maxStep);

  StepEvents step(double dt, {required bool pushing}) {
    final ev = StepEvents();
    if (state == ClimbState.over) return ev;
    t += dt;
    final prevY = y;

    if (state == ClimbState.falling) {
      v -= Phys.fallAcc * dt;
      y += v * dt;
      if (y <= 0) {
        y = v = 0;
        state = ClimbState.over;
        ev.over = true;
      }
    } else {
      final side = Phys.maxSide / laneWidth * dt;
      x += (targetX - x).clamp(-side, side);
      final grip = mountain.version >= 2 ? mountain.pushAt(y) : 1.0;
      v += (pushing ? Phys.pushAcc * grip : -Phys.gravity) * dt;
      v = v.clamp(-Phys.maxDown, Phys.maxUp * grip);
      y += v * dt;
      if (y < 0) y = v = 0;
      if (y > max) {
        max = y;
        final next = max.floor();
        ev.gained = next - score;
        score = next;
      }
      figureY = y;
      if (max > 0) {
        // Standing still is not free, and losing ground costs more.
        if (!pushing) will -= Will.idleDrain * dt;
        if (y < prevY) will -= Will.slideDrain * (prevY - y);
        will = (will + Will.perMeter * ev.gained).clamp(0.0, 1.0);
      }
      if (mountain.inRange(y - 1.5, y + 1.5).any((r) => r.hits(t, y, x))) {
        state = ClimbState.falling;
        if (v > 0) v = 0;
        ev.crashed = true;
      } else if (will <= 0) {
        state = ClimbState.falling;
        if (v > 0) v = 0;
        gaveUp = ev.gaveUp = true;
      }
    }

    rotation += (y - prevY) / ballRadius;
    return ev;
  }
}
