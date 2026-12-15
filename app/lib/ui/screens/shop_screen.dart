import 'package:flutter/material.dart';
import 'package:sisyphus_core/sisyphus_core.dart';

import '../../copy.dart';
import '../../game/sprites.dart';
import '../../models/look_model.dart';
import '../theme.dart';
import '../widgets/game_button.dart';
import '../widgets/panel.dart';
import '../widgets/portrait.dart';
import '../widgets/pusher_preview.dart';

/// Choose who pushes the stone, and in what. Looks never change the score.
class ShopScreen extends StatefulWidget {
  const ShopScreen({
    super.key,
    required this.looks,
    this.sprites,
    required this.signedIn,
    required this.onWear,
    required this.onBuy,
    required this.onBack,
  });

  final LookModel looks;
  final Sprites? sprites;
  final bool signedIn;
  final void Function(Skin skin) onWear, onBuy;
  final VoidCallback onBack;

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  late String _character = widget.looks.look.characterId;

  /// The skin shown in the portrait: tapped last, else worn, else free.
  String? _preview;

  @override
  void initState() {
    super.initState();
    _worn = widget.looks.look.skinId;
    widget.looks.addListener(_lookChanged);
  }

  @override
  void didUpdateWidget(ShopScreen old) {
    super.didUpdateWidget(old);
    if (old.looks != widget.looks) {
      old.looks.removeListener(_lookChanged);
      widget.looks.addListener(_lookChanged);
    }
  }

  @override
  void dispose() {
    widget.looks.removeListener(_lookChanged);
    super.dispose();
  }

  // Once something new is worn (here or from the server), show that.
  String? _worn;
  void _lookChanged() {
    final now = widget.looks.look.skinId;
    if (now != _worn) {
      _worn = now;
      if (mounted) setState(() => _preview = null);
    }
  }

  String get _previewSkin {
    final tapped = _preview;
    if (tapped != null && skinById(tapped)?.characterId == _character) return tapped;
    final worn = widget.looks.look;
    return worn.characterId == _character ? worn.skinId : defaultSkinOf(_character).id;
  }

  @override
  Widget build(BuildContext context) {
    final looks = widget.looks;
    return Panel(maxWidth: 440, children: [
      Text(Copy.shopTitle, style: TextStyles.heading),
      const SizedBox(height: 4),
      Text(Copy.shopSubtitle, textAlign: TextAlign.center, style: TextStyles.small),
      const SizedBox(height: 14),
      if (hasPortrait(_previewSkin)) ...[
        Portrait(_previewSkin),
        const SizedBox(height: 6),
        Text(Copy.skinName(skinById(_previewSkin)!), style: const TextStyle(color: Palette.muted, fontSize: 12)),
        const SizedBox(height: 10),
      ],
      Row(children: [
        for (final c in characters)
          Expanded(
            child: _CharacterCard(
              character: c,
              look: looks.look.characterId == c.id ? looks.look : Look(c.id, defaultSkinOf(c.id).id),
              sprites: widget.sprites,
              selected: _character == c.id,
              onTap: () => setState(() {
                _character = c.id;
                _preview = null;
              }),
            ),
          ),
      ]),
      const SizedBox(height: 10),
      for (final skin in skinsOf(_character))
        _SkinRow(
          skin: skin,
          looks: looks,
          sprites: widget.sprites,
          signedIn: widget.signedIn,
          previewed: _previewSkin == skin.id,
          // pressing Wear or Buy shows that skin too, so the portrait never
          // stays on one tapped earlier
          onWear: () {
            setState(() => _preview = skin.id);
            widget.onWear(skin);
          },
          onBuy: () {
            setState(() => _preview = skin.id);
            widget.onBuy(skin);
          },
          onPreview: () => setState(() => _preview = skin.id),
        ),
      if (!looks.shopOpen) ...[
        const SizedBox(height: 8),
        Text(Copy.shopClosed, textAlign: TextAlign.center, style: TextStyles.small),
      ],
      GameButton(Copy.back, onPressed: widget.onBack),
    ]);
  }
}

class _CharacterCard extends StatelessWidget {
  const _CharacterCard(
      {required this.character, required this.look, required this.selected, required this.onTap, this.sprites});

  final Character character;
  final Look look;
  final Sprites? sprites;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: selected ? const Color(0x1FE8A95B) : const Color(0x0AFFFFFF),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: selected ? Palette.accent : Palette.hairline, width: selected ? 1.5 : 1),
            ),
            child: Column(children: [
              PusherPreview(look, sprite: sprites?.of(look.skinId)),
              const SizedBox(height: 6),
              Text(Copy.characterName(character), style: const TextStyle(fontWeight: FontWeight.w800, color: Palette.ink)),
              Text(Copy.free, style: TextStyles.small),
            ]),
          ),
        ),
      );
}

class _SkinRow extends StatelessWidget {
  const _SkinRow({
    required this.skin,
    required this.looks,
    this.sprites,
    required this.signedIn,
    required this.onWear,
    required this.onBuy,
    required this.onPreview,
    this.previewed = false,
  });

  final Skin skin;
  final bool previewed;
  final LookModel looks;
  final Sprites? sprites;
  final bool signedIn;
  final VoidCallback onWear, onBuy, onPreview;

  @override
  Widget build(BuildContext context) {
    final wearing = looks.wears(skin);
    final owned = looks.owns(skin);
    final buying = looks.buying == skin.id;
    final Widget action;
    if (wearing) {
      action = Text(Copy.wearing, style: TextStyle(color: Palette.accent, fontWeight: FontWeight.w700));
    } else if (owned) {
      action = OutlinedButton(onPressed: signedIn ? onWear : null, child: Text(Copy.wear));
    } else if (skin.unlockedBy != null) {
      action = const Icon(Icons.lock_outline, size: 18, color: Palette.muted);
    } else if (buying) {
      action = const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2));
    } else {
      action = FilledButton(
        onPressed: signedIn && looks.shopOpen && looks.buying == null ? onBuy : null,
        child: Text(Copy.buyFor(skin.price)),
      );
    }
    return InkWell(
      onTap: onPreview,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: previewed ? const Color(0x14FFFFFF) : const Color(0x0AFFFFFF),
          border: Border.all(color: wearing ? Palette.accent : (previewed ? Palette.muted : Palette.hairline)),
        ),
        child: Row(children: [
          PusherPreview(Look(skin.characterId, skin.id), size: const Size(52, 66), sprite: sprites?.of(skin.id)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(Copy.skinName(skin), style: const TextStyle(fontWeight: FontWeight.w800, color: Palette.ink)),
              Text(Copy.skinBlurb(skin), style: TextStyles.small),
              if (skin.unlockedBy != null && !owned)
                if (featById(skin.unlockedBy!) case final feat?)
                  Text(Copy.unlockBy(Copy.featGoal(feat)), style: const TextStyle(fontSize: 12, color: Palette.accent)),
            ]),
          ),
          const SizedBox(width: 10),
          action,
        ]),
      ),
    );
  }
}
