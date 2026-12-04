import 'dart:math';

import 'package:flutter/material.dart';
import 'package:sisyphus_core/sisyphus_core.dart' show laneWidth;

import '../../copy.dart';
import '../../game/scenery.dart';
import '../theme.dart';

/// Shown on the very first launch: the camera rises slowly through every
/// zone of the mountain while the myth is told in a few lines, then the
/// name appears. A tap skips ahead; at the end, a tap begins.
class OpeningScreen extends StatefulWidget {
  const OpeningScreen({super.key, required this.onDone});

  final VoidCallback onDone;

  static const length = Duration(seconds: 17);

  @override
  State<OpeningScreen> createState() => _OpeningScreenState();
}

class _OpeningScreenState extends State<OpeningScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: OpeningScreen.length)..forward();

  /// Where each line shows, as fractions of the opening.
  static const _times = [(0.03, 0.22), (0.22, 0.42), (0.42, 0.56), (0.56, 0.74)];

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// Jumps to the name and plays on from there.
  void _skip() {
    _c
      ..value = 0.8
      ..forward();
  }

  void _tap() {
    if (_c.value < 0.8) {
      _skip();
    } else {
      widget.onDone();
    }
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _tap,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            final lines = Copy.openingLines;
            return Stack(fit: StackFit.expand, children: [
              CustomPaint(painter: _Rise(t, _c.lastElapsedDuration?.inMicroseconds ?? 0)),
              for (final (i, (from, to)) in _times.indexed)
                if (i < lines.length && t >= from && t <= to)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Opacity(
                        opacity: _fade(t, from, to),
                        child: Text(lines[i],
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: Palette.ink,
                                fontSize: 20,
                                height: 1.6,
                                fontStyle: FontStyle.italic,
                                shadows: TextStyles.shadow)),
                      ),
                    ),
                  ),
              if (t >= 0.76)
                Center(
                  child: Opacity(
                    opacity: ((t - 0.76) / 0.1).clamp(0.0, 1.0),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Text.rich(TextSpan(text: 'Sisyphus', style: TextStyles.display, children: [
                        TextSpan(text: 'ball', style: TextStyle(fontWeight: FontWeight.w300, color: Palette.stone)),
                      ])),
                      const SizedBox(height: 8),
                      Text(Copy.tagline, style: TextStyles.muted),
                      const SizedBox(height: 40),
                      if (t >= 0.9)
                        Opacity(
                          opacity: 0.5 + 0.5 * sin(t * 60).abs(),
                          child: Text(Copy.tapToBegin, style: const TextStyle(color: Palette.accent, fontSize: 15)),
                        ),
                    ]),
                  ),
                ),
              if (t < 0.8)
                Positioned(
                  top: 0,
                  right: 0,
                  child: SafeArea(
                    child: TextButton(
                      onPressed: _skip,
                      style: TextButton.styleFrom(foregroundColor: Palette.muted),
                      child: Text(Copy.skip),
                    ),
                  ),
                ),
            ]);
          },
        ),
      );

  static double _fade(double t, double from, double to) {
    final edge = (to - from) * 0.25;
    return min((t - from) / edge, (to - t) / edge).clamp(0.0, 1.0);
  }
}

/// The mountain seen rising: from the foot to the stars.
class _Rise extends CustomPainter {
  _Rise(this.t, this.micros);

  final double t;
  final int micros;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    final eased = Curves.easeInOutSine.transform(t);
    final cameraY = eased * 330;
    final scale = min(size.width, 480.0) / laneWidth;
    final time = micros / 1e6;
    paintBackdrop(canvas, area, cameraY: cameraY, scale: scale, anchorY: size.height * 0.68, time: time);
    paintAtmosphere(canvas, area, cameraY: cameraY, scale: scale, time: time);
    canvas.drawRect(area, Paint()..color = const Color(0x33000000));
  }

  @override
  bool shouldRepaint(_Rise old) => old.t != t;
}
