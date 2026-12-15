import 'dart:math';
import 'dart:ui' as ui show Image, PointMode;

import 'package:flutter/material.dart';
import 'package:sisyphus_core/sisyphus_core.dart';

import '../ui/theme.dart' show koreanFallback;
import '../copy.dart';
import 'game_controller.dart';
import 'ghost_route.dart';
import 'pusher_painter.dart';
import 'scene.dart';
import 'scenery.dart';

/// Paints every lane side by side, repainting whenever the game ticks.
class GamePainter extends CustomPainter {
  GamePainter(this.game, this.overlay) : super(repaint: game);

  final GameController game;
  final SceneOverlay overlay;

  static const _laneColors = [Color(0xFFE8A95B), Color(0xFF7FC4E8)];

  @override
  void paint(Canvas canvas, Size size) {
    final lanes = game.lanes;
    final time = game.clock;
    if (lanes.length == 1) {
      final lane = lanes.first;
      final w = min(size.width, 480.0);
      final full = Offset.zero & size;
      final scale = w / laneWidth;
      // the scenery spans the whole screen, the path only its middle
      paintBackdrop(canvas, full, cameraY: lane.cameraY, scale: scale, anchorY: size.height * _LanePainter.anchor, time: time);
      _LanePainter(canvas, Rect.fromLTWH((size.width - w) / 2, 0, w, size.height), lane, time).paint(
          ghosts: overlay.ghosts,
          markers: overlay.markers,
          engravings: overlay.engravings,
          look: overlay.look,
          sprite: overlay.sprite,
          figure: const Color(0xFFEFE6D8));
      paintAtmosphere(canvas, full, cameraY: lane.cameraY, scale: scale, time: time);
      _LanePainter(canvas, Rect.fromLTWH((size.width - w) / 2, 0, w, size.height), lane, time).banner();
      return;
    }
    final w = size.width / lanes.length;
    for (final (i, lane) in lanes.indexed) {
      final r = Rect.fromLTWH(i * w, 0, w, size.height);
      canvas
        ..save()
        ..clipRect(r);
      paintBackdrop(canvas, r,
          cameraY: lane.cameraY, scale: w / laneWidth, anchorY: size.height * _LanePainter.anchor, time: time);
      _LanePainter(canvas, r, lane, time).paint(figure: _laneColors[i % 2]);
      paintAtmosphere(canvas, r, cameraY: lane.cameraY, scale: w / laneWidth, time: time);
      _LanePainter(canvas, r, lane, time).banner();
      canvas.restore();
    }
    canvas.drawRect(Rect.fromLTWH(w - 1, 0, 2, size.height), Paint()..color = const Color(0x55000000));
  }

  @override
  bool shouldRepaint(covariant GamePainter old) => old.game != game || old.overlay != overlay;
}

/// Draws one mountain path. World height `y` (meters) maps to the screen so
/// the stone sits at [_anchor] of the height, following the lane camera.
class _LanePainter {
  _LanePainter(this.canvas, this.rect, this.lane, this.time)
      : scale = rect.width / laneWidth,
        anchorY = rect.height * anchor,
        look = ZoneLook.at(lane.cameraY) {
    lo = lane.cameraY - (rect.height - anchorY) / scale - 1;
    hi = lane.cameraY + anchorY / scale + 1;
  }

  static const anchor = 0.68;

  /// Bottom of the score shown over the top of a solo climb.
  static const _hudBottom = 130.0;

  final Canvas canvas;
  final Rect rect;
  final Lane lane;
  final double time; // for animation only
  final ZoneLook look;
  final double scale; // pixels per meter
  final double anchorY;
  late final double lo, hi; // visible height range (m)

  double get w => rect.width;
  double get h => rect.height;
  double get pathLeft => w * 0.04;
  double get pathRight => w * 0.96;

  /// Where the stone (and Sisyphus under it) is across the path.
  double get ballX => lane.viewX * w;
  double get stoneRadius => ballRadius * scale;
  double get fontSize => max(10.0, scale * 0.32);
  Climber get climber => lane.climber;

  double toScreen(double y) => anchorY - (y - lane.cameraY) * scale;

  void paint({
    List<Ghost> ghosts = const [],
    List<Marker> markers = const [],
    List<Engraving> engravings = const [],
    Look? look,
    ui.Image? sprite,
    required Color figure,
  }) {
    final quake = lane.shake * lane.shake * max(4.0, w * 0.025);
    canvas
      ..save()
      ..clipRect(rect)
      ..translate(rect.left + sin(climber.t * 83) * quake, cos(climber.t * 71) * quake + lane.cameraKick.value * scale);
    _path();
    _scree();
    _ground();
    _heightTicks();
    _engravings(engravings);
    _markers(markers);
    _rocks();
    _route();
    _ghosts(ghosts);
    _bestGhost();
    _figure(figure, look, sprite);
    _stone();
    _will();
    _dust();
    _popups();
    canvas.restore();
  }

  /// The path: a darker band of rock between two jagged cliff walls that
  /// scroll with the climb.
  void _path() {
    canvas.drawRect(
      Rect.fromLTRB(pathLeft, 0, pathRight, h),
      Paint()
        ..shader = LinearGradient(colors: [
          look.cliff.withValues(alpha: 0.42),
          look.cliff.withValues(alpha: 0.12),
          look.cliff.withValues(alpha: 0.42),
        ]).createShader(Rect.fromLTRB(pathLeft, 0, pathRight, h)),
    );
    // faint ledges across the path
    final ledge = Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.025);
    for (var m = lo.floor(); m <= hi; m++) {
      if (noise(m, 5) < 0.6) continue;
      final sy = toScreen(m + noise(m, 6));
      final x0 = pathLeft + noise(m, 7) * w * 0.5, len = w * (0.15 + noise(m, 8) * 0.3);
      canvas.drawRect(Rect.fromLTWH(x0, sy, len, 1.5), ledge);
    }
    for (final left in [true, false]) {
      final wall = Path();
      final edge = <Offset>[];
      for (var m = lo.floor() - 1; m <= hi + 1; m++) {
        final jut = w * (0.035 + 0.03 * noise(m, left ? 1 : 2));
        edge.add(Offset(left ? jut : w - jut, toScreen(m.toDouble())));
      }
      wall.moveTo(left ? 0 : w, edge.first.dy);
      for (final p in edge) {
        wall.lineTo(p.dx, p.dy);
      }
      wall
        ..lineTo(left ? 0 : w, edge.last.dy)
        ..close();
      final face = Rect.fromLTRB(left ? 0 : w * 0.9, 0, left ? w * 0.1 : w, h);
      canvas
        ..drawPath(
            wall,
            Paint()
              ..shader = LinearGradient(
                begin: left ? Alignment.centerLeft : Alignment.centerRight,
                end: left ? Alignment.centerRight : Alignment.centerLeft,
                colors: [Color.lerp(look.cliff, const Color(0xFF000000), 0.5)!, look.cliff],
              ).createShader(face))
        ..drawPoints(
            ui.PointMode.polygon,
            edge,
            Paint()
              ..strokeWidth = 1.5
              ..color = look.stone.withValues(alpha: 0.35));
    }
  }

  void _ground() {
    final groundY = toScreen(0) + stoneRadius;
    if (groundY >= h) return;
    final ground = Rect.fromLTRB(0, groundY, w, h);
    canvas
      ..drawRect(
          ground,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [look.cliff, Color.lerp(look.cliff, const Color(0xFF000000), 0.6)!],
            ).createShader(ground))
      ..drawRect(Rect.fromLTWH(0, groundY, w, 2), Paint()..color = look.stone.withValues(alpha: 0.5));
  }

  /// The name of a zone reached for the first time, fading in and out.
  void banner() {
    final z = lane.banner;
    if (z == null) return;
    final age = lane.bannerAge;
    final fade = (min(age / 0.5, (GameController.bannerTime - age) / 0.8)).clamp(0.0, 1.0);
    canvas
      ..save()
      ..translate(rect.left, 0);
    final y = h * 0.3 - (1 - fade) * 10;
    canvas.drawRect(
      Rect.fromCenter(center: Offset(w / 2, y + 8), width: w, height: 86),
      Paint()
        ..shader = LinearGradient(colors: [
          const Color(0x00000000),
          const Color(0x99000000).withValues(alpha: 0.6 * fade),
          const Color(0x00000000),
        ]).createShader(Rect.fromLTWH(0, y - 35, w, 86)),
    );
    _text(Copy.zoneName(z), Offset(w / 2, y), look.glow.withValues(alpha: fade),
        align: TextAlign.center, size: max(20, w * 0.06), bold: true);
    _text(Copy.zoneLine(z), Offset(w / 2, y + 30), const Color(0xFFEFE6D8).withValues(alpha: 0.85 * fade),
        align: TextAlign.center, size: max(12, w * 0.034), italic: true);
    canvas.restore();
  }

  /// A tick per meter (one point), a labelled line every 10 m.
  void _heightTicks() {
    final tick = Paint()..color = const Color(0x26EFE6D8);
    final line = Paint()..color = const Color(0x1FEFE6D8);
    for (var m = max(1, lo.ceil()); m <= hi; m++) {
      final sy = toScreen(m.toDouble());
      if (m % 10 == 0) {
        canvas.drawRect(Rect.fromLTRB(pathLeft, sy, pathRight, sy + 1), line);
        _text('$m', Offset(pathLeft + 4, sy - 8), const Color(0x59EFE6D8));
      } else {
        canvas
          ..drawRect(Rect.fromLTWH(pathLeft, sy, 6, 1), tick)
          ..drawRect(Rect.fromLTWH(pathRight - 6, sy, 6, 1), tick);
      }
    }
  }

  void _markers(List<Marker> markers) {
    for (final mk in markers) {
      if (mk.height <= 0 || mk.height < lo || mk.height > hi) continue;
      final sy = toScreen(mk.height);
      final paint = Paint()..color = Color(mk.color);
      for (var x = pathLeft; x < pathRight; x += 12) {
        canvas.drawLine(Offset(x, sy), Offset(min(x + 6, pathRight), sy), paint);
      }
      _text(mk.label, Offset(pathRight - 4, sy - 9), Color(mk.color), align: TextAlign.right);
    }
  }

  /// 0 under the score at the top of the screen, 1 below it: words and
  /// names fade out there instead of running into it.
  double _belowHud(double sy) => ((sy - _hudBottom) / 48).clamp(0.0, 1.0);

  /// Carved words, cut into the left wall of the path at their height. When
  /// several share a height, only the newest few are shown. Words at a
  /// 10 m line start after its label.
  void _engravings(List<Engraving> engravings) {
    final perHeight = <int, int>{};
    for (final e in engravings.reversed) {
      if (e.height < lo || e.height > hi) continue;
      final slot = perHeight.update(e.height.round(), (n) => n + 1, ifAbsent: () => 0);
      if (slot > 2) continue;
      final sy = toScreen(e.height) - slot * (fontSize + 6);
      final fade = _belowHud(sy);
      if (fade == 0) continue;
      final nearLabel = slot == 0 && (e.height - (e.height / 10).round() * 10).abs() < 0.8;
      final left = pathLeft + (nearLabel ? fontSize * 2.6 : 0);
      canvas.drawRect(Rect.fromLTWH(left, sy, 3, fontSize + 2),
          Paint()..color = const Color(0x40C9B79C).withValues(alpha: 0.25 * fade));
      _text('“${e.text}” — ${e.author}', Offset(left + 8, sy + fontSize / 2 + 1),
          const Color(0xFFC9B79C).withValues(alpha: 0.7 * fade),
          italic: true);
    }
  }

  void _rocks() {
    for (final obstacle in climber.mountain.inRange(lo, hi)) {
      switch (obstacle) {
        case Rock():
          _rock(obstacle);
        case Gate():
          _gate(obstacle);
        case Rockfall():
          _rockfall(obstacle);
      }
    }
  }

  /// A sweeping rock: a rough, shaded slab of stone with a crack or two,
  /// its own shape every time, casting a shadow on the path.
  void _rock(Rock rock) {
    final cx = rock.xAt(climber.t) * w;
    final rw = rock.width * w, rh = rockThickness * scale;
    final sy = toScreen(rock.y);
    final id = (rock.y * 97).round();
    final outline = Path();
    const corners = 12;
    for (var i = 0; i < corners; i++) {
      final a = i / corners * 2 * pi;
      final bump = 0.82 + 0.22 * noise(id, i);
      final p = Offset(cx + cos(a) * rw / 2 * bump, sy + sin(a) * rh / 2 * (0.9 + 0.3 * noise(id, i + 20)));
      i == 0 ? outline.moveTo(p.dx, p.dy) : outline.lineTo(p.dx, p.dy);
    }
    outline.close();
    final box = Rect.fromCenter(center: Offset(cx, sy), width: rw, height: rh);
    canvas
      ..drawOval(box.shift(Offset(rw * 0.04, rh * 0.45)).deflate(rh * 0.15),
          Paint()..color = const Color(0x66000000))
      ..drawPath(
          outline,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.lerp(look.stone, const Color(0xFFFFFFFF), 0.18)!,
                look.stone,
                Color.lerp(look.stone, const Color(0xFF000000), 0.55)!,
              ],
              stops: const [0, 0.45, 1],
            ).createShader(box))
      ..drawPath(
          outline,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = const Color(0x59000000));
    final crack = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = const Color(0x66000000);
    for (var c = 0; c < 2; c++) {
      final x0 = cx + (noise(id, 40 + c) - 0.5) * rw * 0.6;
      canvas.drawPath(
          Path()
            ..moveTo(x0, sy - rh * 0.4)
            ..lineTo(x0 + (noise(id, 50 + c) - 0.5) * rh, sy)
            ..lineTo(x0 + (noise(id, 60 + c) - 0.5) * rh * 1.4, sy + rh * 0.3),
          crack);
    }
  }

  /// Loose scree: a stretch of gravel where the push is weak.
  void _scree() {
    final m = climber.mountain;
    if (m.version < 2) return;
    m.ensure(hi + 1);
    for (final (from, to) in m.scree) {
      if (to < lo || from > hi) continue;
      final top = toScreen(to), bottom = toScreen(from);
      final band = Rect.fromLTRB(pathLeft, top, pathRight, bottom);
      canvas.drawRect(
        band,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              look.stone.withValues(alpha: 0),
              look.stone.withValues(alpha: 0.32),
              look.stone.withValues(alpha: 0.32),
              look.stone.withValues(alpha: 0),
            ],
            stops: const [0, 0.15, 0.85, 1],
          ).createShader(band),
      );
      final light = Paint()..color = Color.lerp(look.stone, const Color(0xFFFFFFFF), 0.25)!.withValues(alpha: 0.7);
      final dark = Paint()..color = Color.lerp(look.stone, const Color(0xFF000000), 0.5)!.withValues(alpha: 0.7);
      final id = (from * 10).round();
      for (var i = 0; i < ((to - from) * 26).round(); i++) {
        final x = pathLeft + noise(id, i) * (pathRight - pathLeft);
        final y = toScreen(from + noise(id, i + 500) * (to - from));
        final r = 1.2 + noise(id, i + 900) * 2.6;
        canvas
          ..drawCircle(Offset(x, y + r * 0.4), r, dark)
          ..drawCircle(Offset(x, y), r, light);
      }
    }
  }

  /// A column where rock keeps falling: dust trickles from the top of its
  /// stretch just before each fall, then the rock tumbles down it.
  void _rockfall(Rockfall f) {
    final cx = f.x * w;
    final top = toScreen(f.y + Rockfall.span / 2), bottom = toScreen(f.y - Rockfall.span / 2);
    final r = Rockfall.radius * scale;
    // the scar it has worn into the path
    canvas.drawRect(
        Rect.fromLTRB(cx - r * 0.7, top, cx + r * 0.7, bottom),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [const Color(0x33000000), const Color(0x00000000)],
          ).createShader(Rect.fromLTRB(cx - r, top, cx + r, bottom)));
    final u = f.cycle(climber.t);
    final rock = f.rockAt(climber.t);
    if (rock == null) {
      // warning: dust trickling in the last part of the quiet time
      final warn = ((u - 0.75) / 0.25).clamp(0.0, 1.0);
      if (warn > 0) {
        final dust = Paint()..color = Color.lerp(look.stone, const Color(0xFFFFFFFF), 0.3)!.withValues(alpha: 0.8 * warn);
        for (var i = 0; i < 6; i++) {
          final fall = ((climber.t * 3 + i / 6) % 1) * r * 4 * warn;
          canvas.drawCircle(Offset(cx + (noise(i, 77) - 0.5) * r, top + fall), 1.8 + noise(i, 78) * 2, dust);
        }
      }
      return;
    }
    final center = Offset(cx, toScreen(rock));
    canvas
      ..drawCircle(center.translate(0, r * 0.3), r, Paint()..color = const Color(0x55000000))
      ..drawCircle(
          center,
          r,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-0.3, -0.4),
              colors: [Color.lerp(look.stone, const Color(0xFFFFFFFF), 0.2)!, Color.lerp(look.stone, const Color(0xFF000000), 0.5)!],
            ).createShader(Rect.fromCircle(center: center, radius: r)));
    // a streak of motion above it
    canvas.drawRect(
        Rect.fromLTRB(cx - r * 0.5, center.dy - r * 3, cx + r * 0.5, center.dy - r * 0.6),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [look.stone.withValues(alpha: 0), look.stone.withValues(alpha: 0.35)],
          ).createShader(Rect.fromLTRB(cx, center.dy - r * 3, cx, center.dy)));
  }

  /// A wall across the path with one opening; the opening glows so the way
  /// through is easy to read (amber when still, blue when it slides).
  void _gate(Gate gate) {
    final sy = toScreen(gate.y);
    final rh = rockThickness * scale;
    final gx = gate.gapAt(climber.t) * w, half = gate.gap / 2 * w;
    final light = gate.speed > 0 ? const Color(0xFF7FC4E8) : const Color(0xFFE8A95B);
    final top = sy - rh / 2, bottom = sy + rh / 2;
    canvas.drawRect(
      Rect.fromLTRB(gx - half, top - rh, gx + half, bottom + rh),
      Paint()
        ..shader = RadialGradient(colors: [light.withValues(alpha: 0.22), light.withValues(alpha: 0)])
            .createShader(Rect.fromCenter(center: Offset(gx, sy), width: half * 2, height: rh * 3)),
    );
    final wall = Paint()..color = Color.lerp(look.stone, const Color(0xFF000000), 0.45)!;
    final joint = Paint()..color = const Color(0x66000000);
    final rim = Paint()..color = const Color(0x2EFFFFFF);
    final brick = max(8.0, scale * 0.7);
    for (final (l, r) in [(0.0, gx - half), (gx + half, w)]) {
      if (r - l < 1) continue;
      canvas
        ..drawRect(Rect.fromLTRB(l, top, r, bottom), wall)
        ..drawRect(Rect.fromLTRB(l, top, r, top + 2), rim)
        ..drawRect(Rect.fromLTRB(l, sy - 0.5, r, sy + 0.5), joint);
      for (var x = l + brick; x < r - 2; x += brick) {
        final offset = ((x - l) / brick).round().isEven ? 0.0 : rh / 2;
        canvas.drawRect(Rect.fromLTWH(x, top + offset, 1, rh / 2), joint);
      }
    }
    final edge = Paint()..color = light.withValues(alpha: 0.85);
    for (final x in [gx - half, gx + half]) {
      if (x > 1 && x < w - 1) canvas.drawRect(Rect.fromLTWH(x - 1.5, top, 3, rh), edge);
    }
  }

  /// The week's best climb, replayed beside this one: a golden see-through
  /// stone with its climber's name, or a note at the edge when out of view.
  void _bestGhost() {
    final g = lane.ghost?.climber;
    if (g == null || g.state == ClimbState.over) return;
    final gold = const Color(0xFFE8C46B);
    if (g.y > hi - 1 || g.y < lo + 1) {
      final ahead = g.y > climber.y;
      final m = (g.y - climber.y).abs().round();
      _text(ahead ? Copy.ghostAhead(lane.ghostName, m) : Copy.ghostBehind(lane.ghostName, m),
          Offset(pathRight - 6, ahead ? _hudBottom + 22 : h - 28), gold.withValues(alpha: 0.85),
          align: TextAlign.right, bold: true);
      return;
    }
    final center = Offset(lane.ghostViewX * w, toScreen(lane.ghostViewY));
    canvas
      ..drawCircle(center, stoneRadius, Paint()..color = gold.withValues(alpha: 0.28))
      ..drawCircle(
          center,
          stoneRadius,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = max(1.5, stoneRadius * 0.08)
            ..color = gold.withValues(alpha: 0.7));
    final sy = center.dy - stoneRadius - 14;
    _text(Copy.ghostLabel(lane.ghostName), Offset(center.dx, sy), gold.withValues(alpha: 0.9 * _belowHud(sy)),
        align: TextAlign.center, bold: true);
  }

  /// The best climber's line through what is still ahead: golden dots from
  /// just above the stone up the screen, brightest close by, where the next
  /// decision is, with a ring where they waited for something to pass. It
  /// stops where their climb ended.
  void _route() {
    final route = lane.ghostRoute;
    if (route == null || climber.state != ClimbState.climbing) return;
    final from = max(lo, climber.y + 1.2), to = min(hi, route.top);
    final dot = Paint()..color = const Color(0xFFE8C46B);
    final r = max(2.0, stoneRadius * 0.11);
    for (var y = (from / GhostRoute.step).ceil() * GhostRoute.step; y <= to; y += GhostRoute.step) {
      final x = route.xAt(y);
      if (x == null) break;
      final ahead = y - climber.y;
      final near = (1 - (ahead - 3) / 14).clamp(0.25, 1.0);
      final sy = toScreen(y);
      dot.color = dot.color.withValues(alpha: 0.55 * near * _belowHud(sy));
      canvas.drawCircle(Offset(x * w, sy), r, dot);
    }
    // where they held back: a ring, and for how long
    for (final (y, seconds) in route.waits) {
      if (y < from || y > to) continue;
      final x = route.xAt(y)! * w, sy = toScreen(y);
      final fade = (1 - (y - climber.y - 3) / 14).clamp(0.35, 1.0) * _belowHud(sy);
      canvas.drawCircle(
          Offset(x, sy),
          max(r * 3.5, stoneRadius * 0.45),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = max(1.2, r * 0.7)
            ..color = const Color(0xFFE8C46B).withValues(alpha: 0.75 * fade));
      final right = x < w / 2;
      _text(Copy.ghostWaited(seconds), Offset(x + (right ? 1 : -1) * max(r * 5, stoneRadius * 0.6), sy),
          const Color(0xFFE8C46B).withValues(alpha: 0.85 * fade),
          align: right ? TextAlign.left : TextAlign.right);
    }
  }

  /// Everyone else pushing their own stone at this very moment.
  void _ghosts(List<Ghost> ghosts) {
    final paint = Paint()..color = const Color(0x47E8DCC6);
    for (final g in ghosts) {
      if (g.height < lo || g.height > hi) continue;
      final sy = toScreen(g.height);
      final gx = g.x * w;
      canvas.drawCircle(Offset(gx, sy), stoneRadius, paint);
      _text(g.name, Offset(gx, sy - stoneRadius - 16), const Color(0x8CEFE6D8).withValues(alpha: 0.55 * _belowHud(sy)),
          align: TextAlign.center);
    }
  }

  /// Sisyphus, leaning into the stone from below. He stays where the stone
  /// slipped away from him.
  void _figure(Color color, Look? look, ui.Image? sprite) => paintPusher(canvas,
      x: lane.figureX.value * w,
      top: toScreen(lane.viewFigureY) + stoneRadius,
      s: scale * 0.5,
      look: look,
      tint: color,
      sprite: sprite,
      lean: lane.lean,
      squash: lane.figureSquash.value);

  void _dust() {
    for (final d in lane.dust) {
      final fade = 1 - d.age / Dust.life;
      canvas.drawCircle(
        Offset(d.x * w, toScreen(d.y)),
        d.size * scale * (1 + d.age),
        Paint()..color = const Color(0xFFC9B79C).withValues(alpha: 0.55 * fade),
      );
    }
  }

  void _stone() {
    final center = Offset(ballX, toScreen(lane.viewY));
    final r = stoneRadius;
    // squash and stretch along the climb, keeping roughly the same bulk
    final squash = lane.stoneSquash.value.clamp(-0.35, 0.35);
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..scale(1 - squash * 0.6, 1 + squash)
      ..translate(-center.dx, -center.dy);
    canvas
      ..drawCircle(
          center,
          r * 1.9,
          Paint()
            ..shader = RadialGradient(colors: [look.glow.withValues(alpha: 0.18), look.glow.withValues(alpha: 0)])
                .createShader(Rect.fromCircle(center: center, radius: r * 1.9)))
      ..drawCircle(center.translate(r * 0.1, r * 0.25), r, Paint()..color = const Color(0x55000000));
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.35),
          colors: [Color(0xFFE2D3BB), Color(0xFF8F7F69)],
        ).createShader(Rect.fromCircle(center: center, radius: r)),
    );
    final grain = Paint()
      ..color = const Color(0x733C3024)
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1, r * 0.08);
    for (var i = 0; i < 3; i++) {
      final a = lane.viewRotation + i * pi * 2 / 3;
      canvas.drawCircle(center + Offset(cos(a), sin(a)) * (r * 0.45), r * 0.18, grain);
    }
    // specks that turn with the stone, and a rim of the zone's light
    for (var i = 0; i < 7; i++) {
      final a = lane.viewRotation * 1.0 + i * 2.39;
      final d = r * (0.2 + 0.65 * noise(i, 90));
      canvas.drawCircle(center + Offset(cos(a), sin(a)) * d, max(0.8, r * 0.05), Paint()..color = const Color(0x553C3024));
    }
    canvas.drawArc(
        Rect.fromCircle(center: center, radius: r - 1),
        -pi * 0.95,
        pi * 0.7,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(1.5, r * 0.1)
          ..color = look.glow.withValues(alpha: 0.45));
    canvas.restore();
  }

  /// The will as a ring around the stone: it empties while nobody pushes and
  /// refills with new height. It turns red and pulses when nearly gone.
  void _will() {
    final c = climber;
    if (c.state != ClimbState.climbing || c.max <= 0) return;
    final center = Offset(ballX, toScreen(lane.viewY));
    final r = stoneRadius + max(4.0, stoneRadius * 0.28);
    final low = c.will < 0.3;
    final pulse = low ? 0.55 + 0.45 * sin(c.t * 12).abs() : 1.0;
    final width = max(3.0, stoneRadius * 0.16);
    canvas.drawCircle(
        center,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = const Color(0x22EFE6D8));
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: r),
      -pi / 2,
      2 * pi * c.will,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..color = Color.lerp(const Color(0xFFE5484D), const Color(0xFFE8A95B), ((c.will - 0.15) / 0.4).clamp(0.0, 1.0))!
            .withValues(alpha: 0.9 * pulse),
    );
  }

  void _popups() {
    for (final p in lane.popups) {
      _text(
        '+1',
        Offset(ballX + stoneRadius * 1.8, toScreen(p.height) - p.age * 30 - 10),
        const Color(0xFFE8A95B).withValues(alpha: max(0, 1 - p.age)),
        size: max(14, scale * 0.5),
        bold: true,
      );
    }
  }

  void _text(String text, Offset at, Color color,
      {TextAlign align = TextAlign.left, double? size, bool bold = false, bool italic = false}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamilyFallback: koreanFallback,
          fontSize: size ?? fontSize,
          color: color,
          fontWeight: bold ? FontWeight.bold : null,
          fontStyle: italic ? FontStyle.italic : null,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: pathRight - pathLeft - 12);
    final dx = switch (align) {
      TextAlign.right => at.dx - tp.width,
      TextAlign.center => at.dx - tp.width / 2,
      _ => at.dx,
    };
    // kept on the path: a name over a stone by the wall would be cut off
    final left = max(4.0, pathLeft), right = min(w - 4, pathRight + 2) - tp.width;
    tp.paint(canvas, Offset(dx.clamp(left, max(left, right)), at.dy - tp.height / 2));
    tp.dispose();
  }
}
