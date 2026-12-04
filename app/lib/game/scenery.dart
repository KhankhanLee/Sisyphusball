import 'dart:math';
import 'dart:ui';

/// The mountain changes as you climb: five zones, each with its own sky,
/// distant ridges, light and drifting particles. Everything is drawn from
/// code (no pictures to download) and blends smoothly from zone to zone.
enum Motes { dust, snow, mist, stars, embers }

class Zone {
  const Zone({
    required this.from,
    required this.skyTop,
    required this.skyBottom,
    required this.farRidge,
    required this.nearRidge,
    required this.cliff,
    required this.stone,
    required this.glow,
    required this.motes,
    required this.moteColor,
    this.stars = 0,
    this.clouds = 0,
  });

  /// Height (m) where this zone begins.
  final double from;
  final Color skyTop, skyBottom;
  final Color farRidge, nearRidge;

  /// The rock walls beside the path, and the rocks on it.
  final Color cliff, stone;

  /// The low sun or moon.
  final Color glow;
  final Motes motes;
  final Color moteColor;

  /// 0..1: how many stars show; how much cloud sea lies below.
  final double stars, clouds;
}

const zones = [
  // I. The Foothills: a warm dusk.
  Zone(
    from: 0,
    skyTop: Color(0xFF2B2340),
    skyBottom: Color(0xFF7A4E5E),
    farRidge: Color(0xFF5B3F57),
    nearRidge: Color(0xFF3A2838),
    cliff: Color(0xFF2E2230),
    stone: Color(0xFF8A7464),
    glow: Color(0xFFFFB47A),
    motes: Motes.dust,
    moteColor: Color(0xFFFFD9A8),
  ),
  // II. The Cliffs: cold blue, light snow.
  Zone(
    from: 60,
    skyTop: Color(0xFF16203A),
    skyBottom: Color(0xFF4C5E82),
    farRidge: Color(0xFF3B4A6B),
    nearRidge: Color(0xFF242E46),
    cliff: Color(0xFF1E2638),
    stone: Color(0xFF7B8496),
    glow: Color(0xFFBFD4FF),
    motes: Motes.snow,
    moteColor: Color(0xFFEAF2FF),
    stars: 0.15,
  ),
  // III. Above the Clouds: pale twilight over a sea of cloud.
  Zone(
    from: 120,
    skyTop: Color(0xFF26294A),
    skyBottom: Color(0xFF9A93B8),
    farRidge: Color(0xFF6E6A94),
    nearRidge: Color(0xFF45426B),
    cliff: Color(0xFF2D2B46),
    stone: Color(0xFF9590A8),
    glow: Color(0xFFFFE2B0),
    motes: Motes.mist,
    moteColor: Color(0xFFFFFFFF),
    stars: 0.3,
    clouds: 1,
  ),
  // IV. The Starfield: night.
  Zone(
    from: 250,
    skyTop: Color(0xFF05050C),
    skyBottom: Color(0xFF1C1838),
    farRidge: Color(0xFF221D3E),
    nearRidge: Color(0xFF131026),
    cliff: Color(0xFF110E20),
    stone: Color(0xFF6A6488),
    glow: Color(0xFFDCE6FF),
    motes: Motes.stars,
    moteColor: Color(0xFFDDE6FF),
    stars: 1,
  ),
  // V. No Summit: almost nothing left but the stone.
  Zone(
    from: 500,
    skyTop: Color(0xFF030206),
    skyBottom: Color(0xFF1A0E1E),
    farRidge: Color(0xFF1A0F1E),
    nearRidge: Color(0xFF0D0710),
    cliff: Color(0xFF0B0610),
    stone: Color(0xFF7A5C66),
    glow: Color(0xFFFF8A6B),
    motes: Motes.embers,
    moteColor: Color(0xFFFF9C70),
    stars: 0.5,
  ),
];

/// How far zones blend into each other (m).
const double _blend = 15;

/// The zone at [height] (its index).
int zoneAt(double height) {
  var i = 0;
  while (i + 1 < zones.length && height >= zones[i + 1].from) {
    i++;
  }
  return i;
}

/// Colors at [height], blended near zone borders.
class ZoneLook {
  ZoneLook._(this.zone, this.next, this.t);

  factory ZoneLook.at(double height) {
    final i = zoneAt(height);
    final next = i + 1 < zones.length ? zones[i + 1] : zones[i];
    final t = i + 1 < zones.length ? ((height - (next.from - _blend)) / _blend).clamp(0.0, 1.0) : 0.0;
    return ZoneLook._(zones[i], next, t);
  }

  final Zone zone, next;
  final double t;

  Color _c(Color Function(Zone z) pick) => Color.lerp(pick(zone), pick(next), t)!;
  double _d(double Function(Zone z) pick) => pick(zone) + (pick(next) - pick(zone)) * t;

  Color get skyTop => _c((z) => z.skyTop);
  Color get skyBottom => _c((z) => z.skyBottom);
  Color get farRidge => _c((z) => z.farRidge);
  Color get nearRidge => _c((z) => z.nearRidge);
  Color get cliff => _c((z) => z.cliff);
  Color get stone => _c((z) => z.stone);
  Color get glow => _c((z) => z.glow);
  double get stars => _d((z) => z.stars);
  double get clouds => _d((z) => z.clouds);

  /// Particles: those of the zone you are mostly in.
  Motes get motes => t < 0.5 ? zone.motes : next.motes;
  Color get moteColor => t < 0.5 ? zone.moteColor : next.moteColor;
}

/// A cheap, repeatable random number in 0..1 for drawing (not for the climb).
double noise(int a, [int b = 0]) {
  var x = (a * 73856093) ^ (b * 19349663) ^ 0x5bd1e995;
  x = (x ^ (x >> 13)) & 0x3fffffff;
  x = (x * 1103515245 + 12345) & 0x3fffffff;
  return x / 0x3fffffff;
}

/// The sky, a low sun or moon, stars, distant ridges at three depths and a
/// sea of cloud, filling [area]. Layers move slower the farther they are.
void paintBackdrop(Canvas canvas, Rect area,
    {required double cameraY, required double scale, required double anchorY, required double time}) {
  final look = ZoneLook.at(cameraY);
  final w = area.width, h = area.height;
  canvas.drawRect(
    area,
    Paint()
      ..shader = Gradient.linear(area.topCenter, area.bottomCenter, [look.skyTop, look.skyBottom]),
  );

  // Stars, nearly still, twinkling.
  if (look.stars > 0.01) {
    final count = (90 * look.stars).round();
    final drift = cameraY * scale * 0.04;
    for (var i = 0; i < count; i++) {
      final x = area.left + noise(i, 1) * w;
      final y = area.top + ((noise(i, 2) * h * 1.4 + drift) % (h * 1.4)) - h * 0.2;
      final twinkle = 0.45 + 0.55 * sin(time * (0.8 + noise(i, 3) * 2.2) + i);
      final r = 0.6 + noise(i, 4) * 1.4;
      canvas.drawCircle(
          Offset(x, y), r, Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.75 * twinkle * look.stars));
    }
  }

  // A low sun or moon, with a wide glow.
  final sun = Offset(area.left + w * 0.72, area.top + h * 0.3 + (cameraY * scale * 0.02) % (h * 0.1));
  canvas
    ..drawCircle(
        sun,
        w * 0.6,
        Paint()
          ..shader = Gradient.radial(
              sun, w * 0.6, [look.glow.withValues(alpha: 0.28), look.glow.withValues(alpha: 0)]))
    ..drawCircle(sun, w * 0.07, Paint()..color = look.glow.withValues(alpha: 0.85));

  // Ridges: far, middle, near.
  for (final (layer, parallax, spacing, color, alpha) in [
    (0, 0.08, 30.0, look.farRidge, 0.8),
    (1, 0.18, 22.0, Color.lerp(look.farRidge, look.nearRidge, 0.5)!, 0.92),
    (2, 0.32, 16.0, look.nearRidge, 1.0),
  ]) {
    _ridges(canvas, area,
        layer: layer,
        parallax: parallax,
        spacing: spacing,
        color: color.withValues(alpha: alpha),
        fogColor: look.skyBottom,
        cameraY: cameraY,
        scale: scale,
        anchorY: anchorY);
  }

  // A sea of cloud far below (above the clouds).
  if (look.clouds > 0.01) {
    final base = area.top + h * 0.78;
    for (var i = 0; i < 9; i++) {
      final x = area.left + ((noise(i, 7) * w * 1.6 + time * (6 + noise(i, 8) * 8)) % (w * 1.6)) - w * 0.3;
      final y = base + noise(i, 9) * h * 0.2;
      final rx = w * (0.25 + noise(i, 10) * 0.25), ry = h * 0.035;
      final rect = Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2);
      canvas.drawOval(
          rect,
          Paint()
            ..shader = Gradient.radial(rect.center, rx, [
              const Color(0xFFFFFFFF).withValues(alpha: 0.22 * look.clouds),
              const Color(0xFFFFFFFF).withValues(alpha: 0),
            ]));
    }
  }
}

void _ridges(Canvas canvas, Rect area,
    {required int layer,
    required double parallax,
    required double spacing,
    required Color color,
    required Color fogColor,
    required double cameraY,
    required double scale,
    required double anchorY}) {
  final w = area.width, h = area.height;
  final virtual = cameraY * parallax; // this layer's own height
  final depth = spacing * scale;
  // Ridge k sits at layer height k * spacing; find the ones on screen.
  final top = virtual + (anchorY - area.top + depth) / scale;
  final bottom = virtual - (area.bottom - anchorY) / scale;
  for (var k = (bottom / spacing).floor() - 1; k <= (top / spacing).ceil(); k++) {
    final base = area.top + anchorY - (k * spacing - virtual) * scale;
    if (base < area.top - depth * 0.2 || base - depth > area.bottom) continue;
    final amp = depth * (0.5 + 0.45 * noise(k, layer));
    final p1 = noise(k, layer + 11) * 6.28, p2 = noise(k, layer + 21) * 6.28, p3 = noise(k, layer + 31) * 6.28;
    final path = Path()..moveTo(area.left, base + depth);
    const steps = 48;
    for (var s = 0; s <= steps; s++) {
      final u = s / steps;
      final crest = 0.55 * sin(u * 2.3 * pi + p1) + 0.3 * sin(u * 5.1 * pi + p2) + 0.15 * sin(u * 11.7 * pi + p3);
      path.lineTo(area.left + u * w, base - amp * (0.5 + 0.5 * crest));
    }
    path
      ..lineTo(area.right, base + depth)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = Gradient.linear(Offset(0, base - amp), Offset(0, base + depth), [
          color,
          Color.lerp(color, fogColor, 0.6)!.withValues(alpha: 0),
        ]),
    );
    if (base > area.top - h) {
      // a faint rim of light along the crest
      canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.04 + 0.03 * layer));
    }
  }
}

/// Particles drifting in front of the climb (dust, snow, mist, stars or
/// embers) and a soft vignette.
void paintAtmosphere(Canvas canvas, Rect area, {required double cameraY, required double scale, required double time}) {
  final look = ZoneLook.at(cameraY);
  final w = area.width, h = area.height;
  final rise = cameraY * scale * 0.9; // particles pass by as you climb
  const n = 36;
  for (var i = 0; i < n; i++) {
    final speed = 8 + noise(i, 41) * 22;
    final (dx, dy, r, a) = switch (look.motes) {
      Motes.dust => (sin(time * 0.5 + i) * 10, -time * speed * 0.3, 1.0 + noise(i, 42) * 1.6, 0.35),
      Motes.snow => (sin(time * 0.8 + i) * 14, time * speed, 1.2 + noise(i, 42) * 1.8, 0.55),
      Motes.mist => (time * speed * 0.6, 0.0, 0.0, 0.0),
      Motes.stars => (0.0, 0.0, 0.8 + noise(i, 42), 0.5 + 0.5 * sin(time * 3 + i)),
      Motes.embers => (sin(time + i) * 8, -time * speed * 0.8, 1.0 + noise(i, 42) * 1.5, 0.6),
    };
    final x = area.left + ((noise(i, 43) * w + dx) % w);
    final y = area.top + ((noise(i, 44) * h + dy + rise) % h);
    if (look.motes == Motes.mist) {
      if (i % 4 != 0) continue; // a few long, soft streaks of cloud
      final band = Rect.fromCenter(center: Offset(x, y), width: w * (0.5 + noise(i, 45) * 0.5), height: 10 + noise(i, 46) * 16);
      canvas.drawOval(
          band,
          Paint()
            ..shader = Gradient.radial(band.center, band.width / 2,
                [look.moteColor.withValues(alpha: 0.10), look.moteColor.withValues(alpha: 0)]));
      continue;
    }
    canvas.drawCircle(Offset(x, y), r, Paint()..color = look.moteColor.withValues(alpha: a.clamp(0.0, 1.0)));
  }
  canvas.drawRect(
    area,
    Paint()
      ..shader = Gradient.radial(area.center, max(w, h) * 0.75, [
        const Color(0x00000000),
        const Color(0x00000000),
        const Color(0x8C000000),
      ], [
        0,
        0.55,
        1
      ]),
  );
}
