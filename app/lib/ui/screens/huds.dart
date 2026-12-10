import 'dart:math';

import 'package:flutter/material.dart';
import 'package:sisyphus_core/sisyphus_core.dart';

import '../../audio/sfx.dart';
import '../../copy.dart';
import '../../game/game_controller.dart';
import '../../models/goals.dart';
import '../../models/player_model.dart';
import '../../models/presence_model.dart';
import '../theme.dart';
import '../widgets/live_dot.dart';

/// Score while climbing alone. Rebuilds with the game, every frame.
class SoloHud extends StatelessWidget {
  const SoloHud({super.key, required this.game, required this.player, required this.presence});

  final GameController game;
  final PlayerModel player;
  final PresenceModel presence;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Align(
            alignment: Alignment.topCenter,
            child: ListenableBuilder(
              listenable: game,
              builder: (context, child) {
                final score = game.lanes.first.climber.score;
                return Column(mainAxisSize: MainAxisSize.min, children: [
                  Text.rich(TextSpan(
                    text: '$score',
                    style: const TextStyle(
                        fontSize: 56, fontWeight: FontWeight.w800, color: Palette.ink, height: 1, shadows: TextStyles.shadow),
                    children: const [TextSpan(text: 'm', style: TextStyle(fontSize: 20, color: Palette.muted))],
                  )),
                  const SizedBox(height: 6),
                  Text(Copy.hudLine(Copy.tierName(tierFor(score)), player.standing.best),
                      style: const TextStyle(fontSize: 13, color: Palette.muted, shadows: TextStyles.shadow)),
                  const SizedBox(height: 4),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    const LiveDot(),
                    Text(Copy.liveCount(presence.count),
                        style: const TextStyle(fontSize: 12, color: Palette.muted, shadows: TextStyles.shadow)),
                  ]),
                  _Milestones(game: game, player: player),
                ]);
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Both scores side by side in 2P mode.
class VersusHud extends StatelessWidget {
  const VersusHud({super.key, required this.game});

  final GameController game;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: ListenableBuilder(
            listenable: game,
            builder: (context, child) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final (i, lane) in game.lanes.indexed)
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: 'P${i + 1}  ', style: const TextStyle(fontSize: 14, color: Palette.accent)),
                      TextSpan(text: '${lane.climber.score}m'),
                    ]),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 28, fontWeight: FontWeight.w800, color: Palette.ink, shadows: TextStyles.shadow),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// "New best!" when the climb passes the player's record, and "New rank"
/// when it reaches a tier above the one they hold: once each per climb.
class _Milestones extends StatefulWidget {
  const _Milestones({required this.game, required this.player});

  final GameController game;
  final PlayerModel player;

  @override
  State<_Milestones> createState() => _MilestonesState();
}

class _MilestonesState extends State<_Milestones> {
  Lane? _lane;
  int _bestBefore = 0, _rankShown = 0;
  bool _bestShown = false;
  String? _message;
  double _at = -10;

  static const _shows = 2.4; // seconds

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final lane = game.lanes.first;
    if (!identical(lane, _lane)) {
      // a new climb
      _lane = lane;
      _bestBefore = widget.player.standing.best;
      _rankShown = tierFor(_bestBefore).min;
      _bestShown = false;
      _message = null;
      // a new player sees what to aim for as the climb begins
      if (nextGoalFeat(widget.player.standing) case final goal?) _say(Copy.goal(goal), chime: false);
    }
    final score = lane.climber.score;
    if (!_bestShown && _bestBefore > 0 && score > _bestBefore) {
      _bestShown = true;
      _say(Copy.newBestToast);
    }
    final tier = tierFor(score);
    if (tier.min > _rankShown) {
      _rankShown = tier.min;
      _say(Copy.newRank(Copy.tierName(tier)));
    }
    final age = game.clock - _at;
    if (_message == null || age > _shows) return const SizedBox(height: 34);
    final fade = min(age / 0.25, (_shows - age) / 0.5).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Opacity(
        opacity: fade,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0xCC14101A),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Palette.accent),
          ),
          child: Text(_message!,
              style: const TextStyle(color: Palette.accent, fontWeight: FontWeight.w800, fontSize: 14)),
        ),
      ),
    );
  }

  void _say(String message, {bool chime = true}) {
    _message = message;
    _at = widget.game.clock;
    if (chime) Sfx.current?.milestone();
  }
}
