import 'package:flutter/material.dart';

import '../../audio/sfx.dart';
import '../theme.dart';

class GameButton extends StatefulWidget {
  const GameButton(this.label, {super.key, this.onPressed, this.primary = false, this.hint});

  final String label;
  final String? hint;
  final VoidCallback? onPressed;
  final bool primary;

  @override
  State<GameButton> createState() => _GameButtonState();
}

/// Sinks a little while pressed, and ticks when it fires.
class _GameButtonState extends State<GameButton> {
  bool _down = false;

  String get label => widget.label;
  String? get hint => widget.hint;
  VoidCallback? get onPressed => widget.onPressed;
  bool get primary => widget.primary;

  void _press(bool down) {
    if (onPressed != null && down != _down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => _press(true),
        onPointerUp: (_) => _press(false),
        onPointerCancel: (_) => _press(false),
        child: AnimatedScale(
          scale: _down ? 0.96 : 1,
          duration: const Duration(milliseconds: 90),
          child: _button(context),
        ),
      );

  Widget _button(BuildContext context) {
    final fg = primary ? const Color(0xFF23180B) : Palette.ink;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SizedBox(
        width: double.infinity,
        child: TextButton(
          onPressed: onPressed == null
              ? null
              : () {
                  Sfx.current?.click();
                  onPressed!();
                },
          style: TextButton.styleFrom(
            backgroundColor: primary ? Palette.accent : const Color(0x0FFFFFFF),
            foregroundColor: fg,
            disabledForegroundColor: fg.withValues(alpha: 0.4),
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: primary ? BorderSide.none : const BorderSide(color: Palette.hairline),
            ),
          ),
          child: Text.rich(TextSpan(children: [
            TextSpan(text: label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            if (hint != null)
              TextSpan(
                text: '  $hint',
                style: TextStyle(fontSize: 12, color: fg.withValues(alpha: 0.65), fontWeight: FontWeight.w400),
              ),
          ])),
        ),
      ),
    );
  }
}
