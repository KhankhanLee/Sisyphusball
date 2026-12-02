import 'package:flutter/material.dart';
import 'package:sisyphus_core/sisyphus_core.dart';

import '../../copy.dart';
import '../../data/models.dart';
import '../theme.dart';
import '../widgets/game_button.dart';
import '../widgets/panel.dart';

/// Every feat: the ones earned (a title to show) and the ones still ahead,
/// with the skins some of them unlock; and the days-in-a-row streak.
class FeatsScreen extends StatelessWidget {
  const FeatsScreen({
    super.key,
    required this.standing,
    required this.signedIn,
    required this.onChoose,
    required this.onBack,
  });

  final Standing standing;
  final bool signedIn;

  /// Shows the title of a feat beside the name; null shows none.
  final void Function(String? featId) onChoose;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final earned = feats.where((f) => standing.feats.contains(f.id)).length;
    return Panel(maxWidth: 460, children: [
      const Text(Copy.featsHeading, style: TextStyles.heading),
      const SizedBox(height: 4),
      const Text(Copy.featsSubtitle, textAlign: TextAlign.center, style: TextStyles.small),
      const SizedBox(height: 12),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text('$earned / ${feats.length}',
            style: const TextStyle(fontWeight: FontWeight.w800, color: Palette.ink, fontSize: 15)),
        if (standing.streak > 0) ...[
          const SizedBox(width: 14),
          const Icon(Icons.local_fire_department, size: 18, color: Palette.accent),
          const SizedBox(width: 4),
          Text(Copy.streak(standing.streak), style: const TextStyle(color: Palette.accent, fontSize: 13)),
        ],
      ]),
      if (!signedIn)
        const Padding(
            padding: EdgeInsets.only(top: 8), child: Text(Copy.signInForFeats, style: TextStyles.small)),
      const SizedBox(height: 6),
      for (final f in feats)
        _FeatRow(
          feat: f,
          earned: standing.feats.contains(f.id),
          shown: standing.title == f.id,
          onShow: signedIn ? () => onChoose(f.id) : null,
        ),
      if (standing.title != null)
        TextButton(
          onPressed: () => onChoose(null),
          style: TextButton.styleFrom(foregroundColor: Palette.muted),
          child: const Text(Copy.noTitle),
        ),
      GameButton(Copy.back, onPressed: onBack),
    ]);
  }
}

class _FeatRow extends StatelessWidget {
  const _FeatRow({required this.feat, required this.earned, required this.shown, this.onShow});

  final Feat feat;
  final bool earned, shown;
  final VoidCallback? onShow;

  @override
  Widget build(BuildContext context) {
    final skin = skins.where((s) => s.unlockedBy == feat.id).firstOrNull;
    final Widget action = shown
        ? const Text(Copy.shown, style: TextStyle(color: Palette.accent, fontWeight: FontWeight.w700))
        : earned
            ? OutlinedButton(onPressed: onShow, child: const Text(Copy.show))
            : const Icon(Icons.lock_outline, size: 18, color: Palette.muted);
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: earned ? const Color(0x14E8A95B) : const Color(0x0AFFFFFF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: shown ? Palette.accent : Palette.hairline),
      ),
      child: Row(children: [
        Icon(earned ? Icons.emoji_events : Icons.emoji_events_outlined,
            size: 22, color: earned ? Palette.accent : Palette.muted),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(feat.title,
                style: TextStyle(fontWeight: FontWeight.w800, color: earned ? Palette.ink : Palette.muted)),
            Text(feat.goal, style: TextStyles.small),
            if (skin != null)
              Text(Copy.unlocks(skin.name), style: const TextStyle(fontSize: 12, color: Palette.accent)),
          ]),
        ),
        const SizedBox(width: 10),
        action,
      ]),
    );
  }
}
