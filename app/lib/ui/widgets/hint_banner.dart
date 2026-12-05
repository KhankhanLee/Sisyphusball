import 'package:flutter/material.dart';

import '../../copy.dart';
import '../../models/tutorial_model.dart';
import '../theme.dart';

/// The current first-run hint, low on the screen where the thumb is.
class HintBanner extends StatelessWidget {
  const HintBanner({super.key, required this.tutorial});

  final TutorialModel tutorial;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: ListenableBuilder(
          listenable: tutorial,
          builder: (context, _) {
            final hint = tutorial.current;
            return Align(
              alignment: const Alignment(0, 0.82),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: hint == null
                    ? const SizedBox.shrink()
                    : Container(
                        key: ValueKey(hint),
                        margin: const EdgeInsets.symmetric(horizontal: 24),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xCC14101A),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: const Color(0x66E8A95B)),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(_icons[hint], size: 18, color: Palette.accent),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(Copy.hint(hint),
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 14, color: Palette.ink, fontWeight: FontWeight.w600)),
                          ),
                        ]),
                      ),
              ),
            );
          },
        ),
      );

  static const _icons = {
    Hint.hold: Icons.touch_app,
    Hint.steer: Icons.swap_horiz,
    Hint.gate: Icons.door_sliding_outlined,
    Hint.will: Icons.favorite_border,
    Hint.rockfall: Icons.arrow_downward,
    Hint.scree: Icons.grain,
  };
}
