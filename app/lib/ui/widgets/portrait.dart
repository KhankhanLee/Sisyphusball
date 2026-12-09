import 'package:flutter/material.dart';
import 'package:sisyphus_core/sisyphus_core.dart' show skinById;

import '../theme.dart';

/// Art that has a drawn portrait (`assets/portraits/{art id}.jpg`). Art can
/// be replaced by dropping in a new file with the same name. Skins that
/// recolor another's art ([Skin.art]) use its portrait under their tint.
const _portraits = {'her-exile', 'her-starlight', 'her-lilac', 'her-herald', 'her-envoy', 'sea-analyst'};

/// Art whose portrait moves: a looping animated WebP
/// (`assets/portraits/{art id}.webp`) shown instead of the still jpg.
const _animated = {'her-herald', 'her-lilac', 'sea-analyst'};

String _art(String skinId) => skinById(skinId)?.artId ?? skinId;

bool hasPortrait(String skinId) => _portraits.contains(_art(skinId));

/// The asset shown for [skinId]'s portrait.
String portraitAsset(String skinId) {
  final art = _art(skinId);
  return 'assets/portraits/$art.${_animated.contains(art) ? 'webp' : 'jpg'}';
}

/// The color washed over [skinId]'s portrait, if it recolors another's art.
Color? portraitTint(String skinId) {
  final t = skinById(skinId)?.tint;
  return t == null ? null : Color(t);
}

/// The large full-body picture (2:3) of a character in a skin, shown in the shop.
class Portrait extends StatelessWidget {
  const Portrait(this.skinId, {super.key, this.height = 330});

  final String skinId;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
        height: height,
        width: height * 2 / 3,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Palette.hairline),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, 10))],
        ),
        clipBehavior: Clip.antiAlias,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: Image.asset(
            portraitAsset(skinId),
            gaplessPlayback: true,
            color: portraitTint(skinId),
            colorBlendMode: BlendMode.srcATop,
            key: ValueKey(skinId),
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
            height: height,
            width: height * 2 / 3,
          ),
        ),
      );
}
