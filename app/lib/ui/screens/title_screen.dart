import 'package:flutter/material.dart';
import 'package:sisyphus_core/sisyphus_core.dart' show featById;

import '../../copy.dart';
import '../../models/leaderboard_model.dart';
import '../../models/player_model.dart';
import '../theme.dart';
import '../widgets/game_button.dart';
import '../widgets/panel.dart';

class TitleScreen extends StatelessWidget {
  const TitleScreen({
    super.key,
    required this.player,
    required this.leaderboard,
    required this.onSolo,
    required this.onVersus,
    required this.onHallOfFame,
    required this.onOpenPage,
    this.onShop,
    this.onFeats,
    this.onStory,
    this.storyHint,
    this.onChangeNickname,
    this.muted,
    this.onToggleSound,
    this.onToggleLanguage,
    this.musicOff,
    this.onToggleMusic,
  });

  final PlayerModel player;
  final LeaderboardModel leaderboard;
  final VoidCallback onSolo, onVersus, onHallOfFame;
  final VoidCallback? onShop;
  final VoidCallback? onFeats;

  /// Shown when there are chapters to read.
  final VoidCallback? onStory;
  final String? storyHint;

  /// Opens a server page such as `privacy` or `terms`.
  final void Function(String path) onOpenPage;

  /// Shown under the player's name when nicknames are on.
  final VoidCallback? onChangeNickname;

  /// Sound setting, shown in the footer when [onToggleSound] is given.
  final bool? muted;
  final VoidCallback? onToggleSound;
  final VoidCallback? onToggleLanguage;
  final bool? musicOff;
  final VoidCallback? onToggleMusic;

  String get _whoAmI => switch (player.status) {
        SignInStatus.pending => Copy.checkingAccount,
        SignInStatus.failed => player.failure ?? Copy.signInFailed,
        SignInStatus.signedIn =>
          Copy.playerLine(player.username, player.player!.guest, _titleOrTier, player.standing.best),
      };

  /// The chosen title, or else the tier.
  String get _titleOrTier => switch (player.standing.title) {
        final id? when featById(id) != null => Copy.featTitle(featById(id)!),
        _ => Copy.tierName(player.tier),
      };

  @override
  Widget build(BuildContext context) {
    final stats = leaderboard.stats;
    return Panel(children: [
      const Text.rich(TextSpan(text: 'Sisyphus', style: TextStyles.display, children: [
        TextSpan(text: 'ball', style: TextStyle(fontWeight: FontWeight.w300, color: Palette.stone)),
      ])),
      const SizedBox(height: 6),
      Text(Copy.tagline, style: TextStyles.muted),
      const SizedBox(height: 16),
      Text(_whoAmI, textAlign: TextAlign.center, style: TextStyles.body),
      if (onChangeNickname != null && player.nicknames && player.isPi)
        _FooterLink(Copy.changeNickname, onChangeNickname!)
      else
        const SizedBox(height: 8),
      GameButton(Copy.playSolo, hint: Copy.playSoloHint, primary: true, onPressed: player.signedIn ? onSolo : null),
      GameButton(Copy.playVersus, hint: Copy.playVersusHint, onPressed: onVersus),
      GameButton(Copy.hallOfFame, onPressed: onHallOfFame),
      if (onStory != null) GameButton(Copy.story, hint: storyHint, onPressed: onStory),
      if (onFeats != null)
        GameButton(Copy.feats,
            hint: player.standing.streak > 0 ? Copy.streak(player.standing.streak) : Copy.featsHint,
            onPressed: onFeats),
      if (onShop != null) GameButton(Copy.shop, hint: Copy.shopHint, onPressed: player.signedIn ? onShop : null),
      const SizedBox(height: 18),
      Text(Copy.howTo, textAlign: TextAlign.center, style: TextStyles.small),
      if (stats.totalRuns > 0) ...[
        const SizedBox(height: 8),
        Text(
          Copy.worldLine(stats.players, stats.totalRuns, stats.totalMeters),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: Palette.accent, height: 1.5),
        ),
      ],
      const SizedBox(height: 6),
      // settings on one line, legal pages on the next; each wraps if narrow
      for (final links in [
        [
          if (onToggleSound != null) _FooterLink(muted == true ? Copy.soundOff : Copy.soundOn, onToggleSound!),
          if (onToggleMusic != null) _FooterLink(musicOff == true ? Copy.musicOff : Copy.musicOn, onToggleMusic!),
          if (onToggleLanguage != null) _FooterLink(Copy.languageLink, onToggleLanguage!),
        ],
        [
          _FooterLink(Copy.privacy, () => onOpenPage('privacy')),
          _FooterLink(Copy.terms, () => onOpenPage('terms')),
        ],
      ])
        if (links.isNotEmpty)
          Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
            for (final (i, link) in links.indexed) ...[
              if (i > 0) const Text('·', style: TextStyles.small),
              link,
            ],
          ]),
    ]);
  }
}

class _FooterLink extends StatelessWidget {
  const _FooterLink(this.label, this.onTap);

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(foregroundColor: Palette.muted, textStyle: const TextStyle(fontSize: 12, fontFamilyFallback: koreanFallback)),
        child: Text(label),
      );
}
