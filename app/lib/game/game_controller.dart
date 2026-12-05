import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:sisyphus_core/sisyphus_core.dart';

import '../data/models.dart' show GhostRun;
import '../events.dart';
import 'scene.dart';
import 'scenery.dart';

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

  /// The figure's tilt in radians: a slight rocking while pushing, a stagger
  /// when the stone breaks away.
  double lean = 0;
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
      ));
    }
    notifyListeners();
  }

  void _frame() {
    final playing = mode != GameMode.idle;
    for (final (i, lane) in lanes.indexed) {
      final c = lane.climber;
      lane._remember();
      if (c.state == ClimbState.over) continue;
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
        _crashEffects(lane);
        notify(StoneCrashed(i, c.score));
      }
      if (ev.gaveUp) {
        _crashEffects(lane, strength: 0.35);
        notify(StoneCrashed(i, c.score, gaveUp: true));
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
        ..ghostFrames = g.frames;
    }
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

  void _crashEffects(Lane lane, {double strength = 1}) {
    final c = lane.climber;
    lane.shake = strength;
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
    final target = switch (c.state) {
      ClimbState.climbing when lane.pushing => 0.05 * sin(c.t * 9),
      ClimbState.climbing => 0.0,
      _ => c.x < 0.5 ? 0.4 : -0.4, // stagger away from the nearer wall's middle
    };
    lane.lean += (target - lane.lean) * min(1, dt * 10);
  }

  static void _agePopups(Lane lane, double dt) {
    for (final p in lane.popups) {
      p.age += dt;
    }
    lane.popups.removeWhere((p) => p.age >= 1);
  }
}
