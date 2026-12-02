import 'dart:math';
import 'dart:ui' as ui show Image;

import 'package:flutter/material.dart';
import 'package:sisyphus_core/sisyphus_core.dart';

import '../ui/theme.dart' show koreanFallback;
import '../copy.dart';
import 'game_controller.dart';
import 'pusher_painter.dart';
import 'scene.dart';

/// Paints every lane side by side, repainting whenever the game ticks.
class GamePainter extends CustomPainter {
  GamePainter(this.game, this.overlay) : super(repaint: game);

  final GameController game;
  final SceneOverlay overlay;

  static const _laneColors = [Color(0xFFE8A95B), Color(0xFF7FC4E8)];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF0E0C14));
    final lanes = game.lanes;
    if (lanes.length == 1) {
      final w = min(size.width, 480.0);
      _LanePainter(canvas, Rect.fromLTWH((size.width - w) / 2, 0, w, size.height), lanes.first).paint(
          ghosts: overlay.ghosts,
          markers: overlay.markers,
          engravings: overlay.engravings,
          look: overlay.look,
          sprite: overlay.sprite,
          figure: const Color(0xFFEFE6D8));
      return;
    }
    final w = size.width / lanes.length;
    for (final (i, lane) in lanes.indexed) {
      _LanePainter(canvas, Rect.fromLTWH(i * w, 0, w, size.height), lane).paint(figure: _laneColors[i % 2]);
    }
    canvas.drawRect(Rect.fromLTWH(w - 1, 0, 2, size.height), Paint()..color = const Color(0x55000000));
  }

  @override
  bool shouldRepaint(covariant GamePainter old) => old.game != game || old.overlay != overlay;
}

/// Draws one mountain path. World height `y` (meters) maps to the screen so
/// the stone sits at [_anchor] of the height, following the lane camera.
class _LanePainter {
  _LanePainter(this.canvas, this.rect, this.lane)
      : scale = rect.width / laneWidth,
        anchorY = rect.height * _anchor {
    lo = lane.cameraY - (rect.height - anchorY) / scale - 1;
    hi = lane.cameraY + anchorY / scale + 1;
  }

  static const _anchor = 0.68;

  /// Bottom of the score shown over the top of a solo climb.
  static const _hudBottom = 130.0;

  final Canvas canvas;
  final Rect rect;
  final Lane lane;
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
      ..translate(rect.left + sin(climber.t * 83) * quake, cos(climber.t * 71) * quake);
    _sky();
    _path();
    _ground();
    _heightTicks();
    _engravings(engravings);
    _markers(markers);
    _rocks();
    _ghosts(ghosts);
    _bestGhost();
    _figure(figure, look, sprite);
    _stone();
    _will();
    _dust();
    _popups();
    canvas.restore();
  }

  /// The sky darkens as you climb: there is no light at the top either.
  void _sky() {
    final depth = (lane.cameraY / 600).clamp(0.0, 1.0);
    final bounds = Rect.fromLTWH(0, 0, w, h);
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(const Color(0xFF2B2340), const Color(0xFF0B0A12), depth)!,
            Color.lerp(const Color(0xFF4A3B4F), const Color(0xFF1A1524), depth)!,
          ],
        ).createShader(bounds),
    );
  }

  void _path() {
    canvas.drawRect(Rect.fromLTRB(pathLeft, 0, pathRight, h), Paint()..color = const Color(0x7314101A));
    final cliff = Paint()..color = const Color(0x59000000);
    canvas
      ..drawRect(Rect.fromLTRB(0, 0, pathLeft, h), cliff)
      ..drawRect(Rect.fromLTRB(pathRight, 0, w, h), cliff);
  }

  void _ground() {
    final groundY = toScreen(0) + stoneRadius;
    if (groundY >= h) return;
    canvas
      ..drawRect(Rect.fromLTRB(0, groundY, w, h), Paint()..color = const Color(0xFF231C2A))
      ..drawRect(Rect.fromLTWH(0, groundY, w, 2), Paint()..color = const Color(0x40EFE6D8));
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
      }
    }
  }

  void _rock(Rock rock) {
    final cx = rock.xAt(climber.t) * w;
    final rw = rock.width * w, rh = rockThickness * scale;
    final sy = toScreen(rock.y);
    canvas
      ..drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset(cx, sy), width: rw, height: rh), Radius.circular(rh / 2)),
          Paint()..color = const Color(0xFF6D6273))
      ..drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(cx - rw / 2 + 3, sy - rh / 2 + 2, rw - 6, rh * 0.35), Radius.circular(rh / 4)),
          Paint()..color = const Color(0x14FFFFFF));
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
    final wall = Paint()..color = const Color(0xFF4A4152);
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
      x: ballX,
      top: toScreen(lane.viewFigureY) + stoneRadius,
      s: scale * 0.5,
      look: look,
      tint: color,
      sprite: sprite,
      lean: lane.lean);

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
    tp.paint(canvas, Offset(dx, at.dy - tp.height / 2));
    tp.dispose();
  }
}
