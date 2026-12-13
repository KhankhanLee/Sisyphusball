import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:sisyphus_core/sisyphus_core.dart';

import '../data/models.dart' show GhostRun;
import '../events.dart';
import 'ghost_route.dart';
import 'scene.dart';
import 'scenery.dart';
import 'spring.dart';

export 'scene.dart' show GameMode;

/// A floating "+1" next to the stone.
class Popup {
  Popup(this.height);

  final double height;
  double age = 0;
}

/// A puff of dust thrown up where the stone struck. [x] is across the path
/// (0..1), [y] the height in meters; both move with their velocities.
class Dust {
  Dust(this.x, this.y, this.vx, this.vy, this.size);

  double x, y;
  final double vx;
  double vy;
  final double size; // radius in meters
  double age = 0;

  static const life = 0.8; // seconds
}

/// One stone on one path (two of them side by side in 2P mode).
class Lane {
  Lane(Mountain mountain) : climber = Climber(mountain);

  final Climber climber;
  double cameraY = 0;
  bool pushing = false;

  /// Held steering keys: -1 left, 1 right, 0 none.
  int steering = 0;

  /// Where the finger is steering to, before rounding to a steering step,
  /// so slow drags still add up.
  double aim = 0.5;

  /// Everything the player did, for the server to replay.
  final log = InputLog();

  /// The highest zone reached this climb, and the one being announced
  /// (with how long its banner has shown).
  int zoneReached = 0;
  int? banner;
  double bannerAge = 0;

  /// The week's best climb, raced alongside (solo only), and who made it.
  ReplayClimber? ghost;
  String ghostName = '';
  int ghostFrames = 0;

  /// The line that climb took, drawn ahead of the stone.
  GhostRoute? ghostRoute;

  // Where things were one frame earlier, and how far the screen is between
  // that frame and the latest (0..1): drawing blends the two, so a display
  // faster than the 60 Hz climb (120 Hz phones) still moves smoothly.
  double _py = 0, _px = 0.5, _pf = 0, _pr = 0, _gy = 0, _gx = 0.5;
  double blend = 1;

  void _remember() {
    final c = climber;
    _py = c.y;
    _px = c.x;
    _pf = c.figureY;
    _pr = c.rotation;
    final g = ghost?.climber;
    if (g != null) {
      _gy = g.y;
      _gx = g.x;
    }
  }

  double _mix(double from, double to) => from + (to - from) * blend;

  double get viewY => _mix(_py, climber.y);
  double get viewX => _mix(_px, climber.x);
  double get viewFigureY => _mix(_pf, climber.figureY);
  double get viewRotation => _mix(_pr, climber.rotation);
  double get ghostViewY => _mix(_gy, ghost!.climber.y);
  double get ghostViewX => _mix(_gx, ghost!.climber.x);
  final popups = <Popup>[];

  /// Screen shake after a crash: 1 right at the hit, fading to 0.
  double shake = 0;

  /// Seconds this lane stays frozen right after a hit (hit-stop): the blow
  /// lands before the stone tumbles. Its climb simply waits, so the record
  /// still has one entry per simulated frame.
  double hitStop = 0;

  // The look of the motion, all springs: none of it touches the climb.

  /// The figure's tilt in radians: a slight rocking while pushing, a
  /// straining tremble when the will runs low, a stagger (overshooting)
  /// when the stone breaks away.
  final _lean = Spring(stiffness: 220, damping: 13);
  double get lean => _lean.value;

  /// How squashed (below 0) or stretched (above 0) the stone is drawn,
  /// along its motion: stretched while it speeds up or tumbles, squashed
  /// for an instant when it is struck or lands.
  final stoneSquash = Spring(stiffness: 420, damping: 15);

  /// The figure crouching (below 0) before a push and springing back up.
  final figureSquash = Spring(stiffness: 300, damping: 14);

  /// Where the figure stands across the path: it trails the stone a little
  /// when steering and overshoots as it stops (follow-through).
  final figureX = Spring(stiffness: 240, damping: 21, value: 0.5);

  /// A jolt of the camera on impact (meters, down is positive).
  final cameraKick = Spring(stiffness: 260, damping: 17);

  bool _wasPushing = false;

  /// What the stone struck this climb ('rock', 'gate', 'rockfall'), if anything.
  String? crashCause;
  final dust = <Dust>[];
}

/// Owns the simulation; [GameView] drives [tick] from a Ticker.
///
/// Two kinds of observers:
///  * as a [Subject] it announces game moments ([RunStarted], [StoneCrashed],
///    [RunEnded]) to the app's services and models;
///  * as a [ChangeNotifier] it tells the painter to redraw every frame.
class GameController extends ChangeNotifier with Subject<AppEvent> {
  GameController({this.seed = defaultSeed, Random? random}) : _random = random ?? Random() {
    _setUp(GameMode.idle);
  }

  int seed;

  /// Which kind of mountain [seed] grows (see latestMountainVersion).
  int mountainVersion = 1;

  /// The week's best climb to race in solo runs on the same mountain.
  GhostRun? ghostRun;
  final Random _random; // only for the looks of dust, never the climb
  GameMode mode = GameMode.idle;
  late Mountain mountain;
  List<Lane> lanes = [];

  /// Seconds since the game began; drives scenery animation, never the climb.
  double clock = 0;

  /// Height of the first stone; what a solo run reports to the server.
  double get height => lanes.first.climber.y;

  void start(GameMode newMode) {
    _setUp(newMode);
    if (newMode != GameMode.idle) notify(RunStarted(newMode));
    notifyListeners();
  }

  void setPushing(int lane, bool pushing) {
    if (lane < lanes.length) lanes[lane].pushing = pushing;
  }

  /// Steers [lane]'s stone by [dx] path widths (a finger dragged sideways).
  void steerBy(int lane, double dx) {
    if (mode == GameMode.idle || lane >= lanes.length) return;
    final l = lanes[lane];
    l.aim = (l.aim + dx).clamp(0.0, 1.0);
    l.climber.steerTo(l.aim);
  }

  /// Keyboard steering for [lane]: -1 left, 1 right, 0 stop.
  void setSteering(int lane, int dir) {
    if (lane < lanes.length) lanes[lane].steering = dir;
  }

  double _pending = 0; // time not yet simulated, less than one frame

  /// Advances by [dt] seconds of real time. The climb itself always moves in
  /// whole frames of [frameTime], so it can be replayed exactly; at most a
  /// few per call, so a backgrounded tab does not teleport the stone.
  void tick(double dt) {
    _pending = min(_pending + dt, frameTime * 6);
    while (_pending >= frameTime) {
      _pending -= frameTime;
      _frame();
    }
    dt = min(dt, 0.1);
    clock += dt;
    for (final lane in lanes) {
      lane.hitStop = max(0, lane.hitStop - dt);
      _announceZones(lane, dt);
      lane.blend = _pending / frameTime;
      _followCamera(lane, dt);
      _agePopups(lane, dt);
      _settle(lane, dt);
    }
    final playing = mode != GameMode.idle;
    if (playing && lanes.every((l) => l.climber.state == ClimbState.over)) {
      final ended = mode;
      mode = GameMode.idle;
      notify(RunEnded(
        ended,
        [for (final l in lanes) l.climber.score],
        [for (final l in lanes) l.log],
        [for (final l in lanes) l.climber.gaveUp],
        [for (final l in lanes) l.crashCause],
      ));
    }
    notifyListeners();
  }

  void _frame() {
    final playing = mode != GameMode.idle;
    for (final (i, lane) in lanes.indexed) {
      final c = lane.climber;
      lane._remember();
      if (c.state == ClimbState.over || lane.hitStop > 0) continue;
      if (playing && lane.steering != 0) {
        c.steerTo(c.x + lane.steering * 0.2);
        lane.aim = c.targetX;
      }
      final ghost = lane.ghost;
      if (ghost != null && lane.ghostFrames > 0) {
        ghost.step();
        lane.ghostFrames--;
      }
      final pushing = playing && lane.pushing;
      if (playing) lane.log.add(pushing: pushing, targetX: c.targetX);
      final ev = c.step(frameTime, pushing: pushing);
      for (var k = 0; k < ev.gained; k++) {
        lane.popups.add(Popup(c.score.toDouble()));
      }
      if (ev.gained > 0) notify(MeterGained(i, c.score));
      if (ev.crashed) {
        lane.crashCause = _struck(c);
        _crashEffects(lane);
        notify(StoneCrashed(i, c.score));
      }
      if (ev.gaveUp) {
        _crashEffects(lane, strength: 0.35);
        notify(StoneCrashed(i, c.score, gaveUp: true));
      }
      if (ev.over) {
        // the stone lands at the foot of the mountain
        lane.stoneSquash.kick(-3);
        lane.cameraKick.kick(3);
        lane.shake = max(lane.shake, 0.2);
      }
    }
  }

  void _setUp(GameMode newMode) {
    mode = newMode;
    _pending = 0;
    mountain = Mountain(seed, mountainVersion);
    lanes = [for (var i = 0; i < (newMode == GameMode.versus ? 2 : 1); i++) Lane(mountain)];
    final g = ghostRun;
    if (newMode == GameMode.solo && g != null && g.seed == seed && g.version == mountainVersion) {
      lanes.first
        ..ghost = ReplayClimber(Mountain(seed, mountainVersion), g.inputs)
        ..ghostName = g.username
        ..ghostFrames = g.frames
        ..ghostRoute = _routeOf(g);
    }
  }

  GhostRun? _tracedRun;
  GhostRoute? _traced;

  /// The best climb's line, worked out once per ghost (not every climb).
  GhostRoute _routeOf(GhostRun g) {
    if (!identical(g, _tracedRun)) {
      _traced = GhostRoute.trace(Mountain(g.seed, g.version), g.inputs, g.frames);
      _tracedRun = g;
    }
    return _traced!;
  }

  // The camera follows the stone, faster while it tumbles down.
  static void _followCamera(Lane lane, double dt) {
    final c = lane.climber;
    final speed = c.state == ClimbState.falling ? 10.0 : 5.0;
    lane.cameraY += (lane.viewY - lane.cameraY) * min(1, dt * speed);
  }

  /// Shows a zone's name the first time a climb reaches it.
  void _announceZones(Lane lane, double dt) {
    if (mode != GameMode.idle) {
      final z = zoneAt(lane.climber.max);
      if (z > lane.zoneReached) {
        lane
          ..zoneReached = z
          ..banner = z
          ..bannerAge = 0;
        notify(ZoneReached(lanes.indexOf(lane), z));
      }
    }
    if (lane.banner != null) {
      lane.bannerAge += dt;
      if (lane.bannerAge > bannerTime) lane.banner = null;
    }
  }

  /// How long a zone's name shows (s).
  static const bannerTime = 3.2;

  /// What [c] has just run into, for the companions to talk about.
  static String? _struck(Climber c) {
    for (final o in c.mountain.inRange(c.y - 1.5, c.y + 1.5)) {
      if (!o.hits(c.t, c.y, c.x)) continue;
      return switch (o) { Gate() => 'gate', Rockfall() => 'rockfall', _ => 'rock' };
    }
    return null;
  }

  /// How long a crash freezes its lane (s), the blow before the tumble.
  static const hitStopTime = 0.09;

  void _crashEffects(Lane lane, {double strength = 1}) {
    final c = lane.climber;
    lane
      ..shake = strength
      ..hitStop = hitStopTime * strength;
    lane.stoneSquash.kick(-7 * strength);
    lane.cameraKick.kick(9 * strength);
    for (var k = 0; k < 14 * strength; k++) {
      final a = pi * (0.1 + 0.8 * _random.nextDouble()); // upward fan
      final speed = 1.5 + _random.nextDouble() * 3;
      lane.dust.add(Dust(
          c.x, c.y + ballRadius * 0.6, cos(a) * speed / laneWidth, sin(a) * speed, 0.06 + _random.nextDouble() * 0.1));
    }
  }

  /// Shake fades, dust drifts and settles, the figure rocks or staggers.
  static void _settle(Lane lane, double dt) {
    lane.shake = max(0, lane.shake - dt * 2.5);
    for (final d in lane.dust) {
      d
        ..age += dt
        ..x += d.vx * dt
        ..vy -= 6 * dt
        ..y += d.vy * dt;
    }
    lane.dust.removeWhere((d) => d.age >= Dust.life);
    final c = lane.climber;
    final climbing = c.state == ClimbState.climbing;
    final pushing = climbing && lane.pushing;

    // Anticipation: a push begins with a crouch and a squeeze of the stone,
    // then both spring through and past their rest.
    if (pushing && !lane._wasPushing) {
      lane.figureSquash.kick(-2.2);
      lane.stoneSquash.kick(-1.2);
    }
    lane._wasPushing = pushing;

    // Straining: the less will left, the more the figure trembles.
    final strain = pushing && c.max > 0 ? max(0.0, 0.35 - c.will) * 0.18 * sin(c.t * 47) : 0.0;
    lane._lean.target = switch (c.state) {
      ClimbState.climbing when lane.pushing => 0.05 * sin(c.t * 9) + strain,
      ClimbState.climbing => 0.0,
      _ => c.x < 0.5 ? 0.4 : -0.4, // stagger away from the nearer wall's middle
    };
    lane.stoneSquash.target = switch (c.state) {
      ClimbState.climbing => (c.v / Phys.maxUp).clamp(-1.0, 1.0) * 0.06, // stretched by speed
      ClimbState.falling => 0.08, // tumbling
      ClimbState.over => 0,
    };
    lane.figureSquash.target = pushing ? 0.015 * sin(c.t * 9 + 1) : 0;
    lane.figureX.target = lane.viewX;
    if (lane.hitStop > 0) return; // the blow holds the pose; only the shake moves
    for (final spring in [lane._lean, lane.stoneSquash, lane.figureSquash, lane.figureX, lane.cameraKick]) {
      spring.step(dt);
    }
  }

  static void _agePopups(Lane lane, double dt) {
    for (final p in lane.popups) {
      p.age += dt;
    }
    lane.popups.removeWhere((p) => p.age >= 1);
  }
}
