import 'dart:math';

import 'package:flutter/material.dart';
import 'package:sisyphus_core/sisyphus_core.dart';

import '../../copy.dart';
import '../../data/models.dart';
import '../theme.dart';
import '../widgets/game_button.dart';
import '../widgets/panel.dart';

/// After a solo climb: the score, the title it earned, and what it means
/// (nothing, and everything).
class SoloResultScreen extends StatelessWidget {
  const SoloResultScreen({
    super.key,
    required this.score,
    required this.result,
    required this.standing,
    required this.players,
    required this.refrain,
    this.companion,
    required this.onAgain,
    required this.onHallOfFame,
    required this.onHome,
    this.carvePrice,
    this.carved = false,
    this.carving = false,
    this.onCarve,
    this.newChapter,
    this.onReadChapter,
    this.firstClimb = false,
    this.nextChapterIn,
    this.goalFeat,
  });

  final int score;
  final RunResult? result; // null while it is being recorded
  final Standing standing;
  final int players;
  final String refrain;

  /// Who comments on the climb, with their line and picture.
  final ({String name, String line, String avatar})? companion;
  final VoidCallback onAgain, onHallOfFame, onHome;

  /// Shown when set: carving words at this climb's height costs this much π.
  final double? carvePrice;
  final bool carved, carving;
  final VoidCallback? onCarve;

  /// The title of a chapter this climb opened, if any.
  final String? newChapter;
  final VoidCallback? onReadChapter;

  /// The player's very first climb: explain what a fall takes and leaves.
  final bool firstClimb;

  /// Meters of total distance until the next chapter opens, if one will.
  final int? nextChapterIn;

  /// The feat to aim for next (see goals.dart), if any.
  final String? goalFeat;

  String get _verdict {
    final r = result;
    if (r == null) return Copy.recording;
    return r.error ?? (r.isBest ? Copy.newBest : Copy.bestSoFar(standing.best));
  }

  @override
  Widget build(BuildContext context) {
    final rank = standing.rank;
    return Panel(children: [
      Text(refrain, textAlign: TextAlign.center, style: TextStyles.refrain),
      if (companion case final c?) _CompanionLine(name: c.name, line: c.line, avatar: c.avatar),
      const SizedBox(height: 10),
      TweenAnimationBuilder<int>(
        tween: IntTween(begin: 0, end: score),
        duration: Duration(milliseconds: 300 + min(score, 100) * 9),
        curve: Curves.easeOutCubic,
        builder: (context, shown, _) => Text.rich(TextSpan(
          text: '$shown',
          style: const TextStyle(fontSize: 72, fontWeight: FontWeight.w800, color: Palette.ink, height: 1),
          children: const [TextSpan(text: 'm', style: TextStyle(fontSize: 24, color: Palette.muted))],
        )),
      ),
      const SizedBox(height: 6),
      Text(_verdict,
          textAlign: TextAlign.center,
          style: TextStyle(color: result?.isBest == true ? Palette.accent : Palette.muted)),
      _WhatStays(
        total: standing.totalMeters,
        runs: standing.runs,
        // the server has counted this climb into the total: show it arrive
        added: result?.standing != null ? score : 0,
        firstClimb: firstClimb,
        nextChapterIn: nextChapterIn,
        goalFeat: goalFeat,
      ),
      _TierCard(best: standing.best),
      if (rank != null)
        Text(Copy.rank(rank, players),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Palette.ink)),
      if (standing.weekRank case final weekRank?)
        Text(Copy.weekRank(weekRank, standing.weekBest),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Palette.accent)),
      for (final id in result?.newFeats ?? const <String>[])
        if (featById(id) case final feat?)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.emoji_events, size: 16, color: Palette.accent),
              const SizedBox(width: 6),
              Text(Copy.newTitle(Copy.featTitle(feat)),
                  style: const TextStyle(color: Palette.accent, fontWeight: FontWeight.w700)),
            ]),
          ),
      if (carved)
        Padding(
          padding: EdgeInsets.only(top: 10),
          child: Text(Copy.carvedHere, style: TextStyle(color: Palette.accent, fontStyle: FontStyle.italic)),
        )
      else if (carvePrice != null && onCarve != null && score > 0 && result != null && result!.error == null)
        GameButton(carving ? Copy.carving : Copy.carve,
            hint: carving ? null : Copy.carveHintLine(carvePrice!), onPressed: carving ? null : onCarve),
      if (newChapter != null && onReadChapter != null)
        GameButton(Copy.readChapter(newChapter!), hint: Copy.story, onPressed: onReadChapter),
      GameButton(Copy.pushAgain, primary: true, onPressed: onAgain),
      GameButton(Copy.hallOfFame, onPressed: onHallOfFame),
      GameButton(Copy.home, onPressed: onHome),
    ]);
  }
}

/// The one number a fall never takes back: the total distance pushed,
/// with this climb's meters arriving in it, and what that total opens next.
class _WhatStays extends StatelessWidget {
  const _WhatStays({
    required this.total,
    required this.runs,
    required this.added,
    required this.firstClimb,
    this.nextChapterIn,
    this.goalFeat,
  });

  final int total, runs, added;
  final bool firstClimb;
  final int? nextChapterIn;
  final String? goalFeat;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 14),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0x0FFFFFFF),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: firstClimb ? Palette.accent : Palette.hairline),
        ),
        child: Column(children: [
          Text(Copy.whatStays.toUpperCase(),
              style: const TextStyle(fontSize: 11, letterSpacing: 1.6, fontWeight: FontWeight.w800, color: Palette.accent)),
          const SizedBox(height: 4),
          TweenAnimationBuilder<int>(
            key: ValueKey(added),
            tween: IntTween(begin: max(0, total - added), end: total),
            duration: Duration(milliseconds: added == 0 ? 0 : 700 + min(added, 100) * 6),
            curve: Curves.easeOutCubic,
            builder: (context, shown, _) => Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(Copy.meters(shown),
                    style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: Palette.ink, height: 1.1)),
                if (added > 0) ...[
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text('+${Copy.meters(added)}',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Palette.accent)),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 2),
          Text('${Copy.totalPushed} · ${Copy.climbs(runs)}', textAlign: TextAlign.center, style: TextStyles.small),
          const SizedBox(height: 8),
          Text(firstClimb ? Copy.firstFallLesson : Copy.totalNeverFalls,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: firstClimb ? 14 : 12,
                  height: 1.4,
                  fontWeight: firstClimb ? FontWeight.w600 : FontWeight.w400,
                  color: firstClimb ? Palette.ink : Palette.muted)),
          if (nextChapterIn case final left?) ...[
            const SizedBox(height: 8),
            Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.menu_book, size: 14, color: Palette.accent),
              const SizedBox(width: 6),
              Flexible(
                child: Text(Copy.nextChapterIn(left),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Palette.accent)),
              ),
            ]),
          ],
          if (goalFeat case final goal?) ...[
            const SizedBox(height: 4),
            Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.flag, size: 14, color: Palette.muted),
              const SizedBox(width: 6),
              Flexible(child: Text(Copy.goal(goal), style: TextStyles.small)),
            ]),
          ],
        ]),
      );
}

class _TierCard extends StatelessWidget {
  const _TierCard({required this.best});

  final int best;

  @override
  Widget build(BuildContext context) {
    final tier = tierFor(best);
    final next = nextTier(best);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0x14E8A95B),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Palette.hairline),
      ),
      child: Column(children: [
        Text(Copy.tierName(tier),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Palette.accent)),
        const SizedBox(height: 6),
        Text(Copy.tierMotto(tier), textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: Palette.ink)),
        const SizedBox(height: 8),
        Text(
          next == null ? Copy.noMoreTiers : Copy.nextTier(Copy.tierName(next), next.min - best),
          textAlign: TextAlign.center,
          style: TextStyles.small,
        ),
      ]),
    );
  }
}

/// A companion's word on the climb: a small round picture, a name, a line.
class _CompanionLine extends StatelessWidget {
  const _CompanionLine({required this.name, required this.line, required this.avatar});

  final String name, line, avatar;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          ClipOval(
            child: Container(
              width: 38,
              height: 38,
              color: const Color(0xFF241D33),
              child: Image.asset(avatar,
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, -0.92),
                  errorBuilder: (_, __, ___) => const Icon(Icons.person, color: Palette.muted)),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: '$name  ', style: const TextStyle(fontWeight: FontWeight.w800, color: Palette.accent)),
                TextSpan(text: line, style: const TextStyle(color: Palette.ink)),
              ]),
              style: const TextStyle(fontSize: 13, height: 1.4),
            ),
          ),
        ]),
      );
}
