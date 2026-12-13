import 'package:flutter/material.dart';
import 'package:sisyphus_core/sisyphus_core.dart';

import '../../copy.dart';
import '../../data/models.dart';
import '../../models/leaderboard_model.dart';
import '../../models/presence_model.dart';
import '../theme.dart';
import '../widgets/game_button.dart';
import '../widgets/live_dot.dart';
import '../widgets/panel.dart';

/// The live ranking (this week's mountain, or all time), the words carved
/// into the mountain (each can be reported), the world totals and who is
/// climbing right now.
class HallOfFameScreen extends StatefulWidget {
  const HallOfFameScreen({
    super.key,
    required this.leaderboard,
    required this.presence,
    required this.me,
    required this.onBack,
    this.carvings = const [],
    this.onReport,
    this.now,
  });

  final LeaderboardModel leaderboard;
  final PresenceModel presence;
  final String me;
  final VoidCallback onBack;
  final List<Carving> carvings;

  /// Reports a carving; null when this player cannot report.
  final void Function(Carving)? onReport;
  final DateTime Function()? now; // for tests

  @override
  State<HallOfFameScreen> createState() => _HallOfFameScreenState();
}

class _HallOfFameScreenState extends State<HallOfFameScreen> {
  bool _weekly = true, _carvings = false;

  void _show({required bool weekly}) => setState(() {
        _weekly = weekly;
        _carvings = false;
      });

  @override
  Widget build(BuildContext context) {
    final leaderboard = widget.leaderboard, presence = widget.presence, me = widget.me;
    final stats = leaderboard.stats;
    final week = leaderboard.week;
    final entries = _weekly ? week.top : leaderboard.top;
    final endsAt = week.endsAt;
    return Panel(maxWidth: 460, children: [
      Text(Copy.hallOfFame, style: TextStyles.heading),
      const SizedBox(height: 4),
      Text(Copy.boardSubtitle, textAlign: TextAlign.center, style: TextStyles.small),
      const SizedBox(height: 14),
      Row(children: [
        _StatTile(Copy.count(stats.players), Copy.statPlayers),
        _StatTile(Copy.meters(stats.totalMeters), Copy.statMeters),
        _StatTile('0', Copy.statSummit),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        _Tab(Copy.thisWeek,
            selected: _weekly && !_carvings, onTap: () => _show(weekly: true)),
        _Tab(Copy.allTime,
            selected: !_weekly && !_carvings, onTap: () => _show(weekly: false)),
        _Tab(Copy.carvingsTab, selected: _carvings, onTap: () => setState(() => _carvings = true)),
      ]),
      if (_carvings)
        _CarvingList(carvings: widget.carvings, me: me, onReport: widget.onReport)
      else ...[
        if (_weekly && endsAt != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(Copy.newMountainIn(endsAt.difference(widget.now?.call() ?? DateTime.now())),
                style: const TextStyle(fontSize: 12, color: Palette.accent)),
          ),
        const SizedBox(height: 6),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.34),
          child: entries.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(_weekly ? Copy.emptyWeek : Copy.emptyBoard,
                      textAlign: TextAlign.center, style: TextStyles.muted))
              : ListView(
                  shrinkWrap: true,
                  children: [for (final e in entries) _RankRow(e, isMe: e.username == me)],
                ),
        ),
      ],
      const SizedBox(height: 16),
      Row(children: [
        LiveDot(),
        Text(Copy.pushingNow, style: TextStyle(fontSize: 14, color: Palette.muted, fontWeight: FontWeight.w600)),
      ]),
      const SizedBox(height: 8),
      Align(
        alignment: Alignment.centerLeft,
        child: presence.climbers.isEmpty
            ? Text(Copy.nobodyPushing, style: TextStyle(fontSize: 12, color: Palette.muted))
            : Wrap(spacing: 6, runSpacing: 6, children: [for (final c in presence.climbers) _ClimberChip(c)]),
      ),
      GameButton(Copy.back, onPressed: widget.onBack),
    ]);
  }
}

/// The newest carvings first, each with a flag to report it.
class _CarvingList extends StatelessWidget {
  const _CarvingList({required this.carvings, required this.me, this.onReport});

  final List<Carving> carvings;
  final String me;
  final void Function(Carving)? onReport;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.38),
        child: carvings.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(16),
                child: Text(Copy.noCarvings, textAlign: TextAlign.center, style: TextStyles.muted))
            : ListView(shrinkWrap: true, children: [
                for (final c in carvings.reversed)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('“${c.text}”',
                              style: const TextStyle(fontSize: 14, fontStyle: FontStyle.italic, color: Palette.ink)),
                          const SizedBox(height: 2),
                          Text(Copy.carvingBy(c.username, c.height), style: TextStyles.small),
                        ]),
                      ),
                      if (onReport != null && c.ref != null && c.username != me)
                        IconButton(
                          tooltip: Copy.report,
                          icon: const Icon(Icons.flag_outlined, size: 18, color: Palette.muted),
                          onPressed: () => onReport!(c),
                        ),
                    ]),
                  ),
              ]),
      );
}

class _Tab extends StatelessWidget {
  const _Tab(this.label, {required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: selected ? Palette.accent : Palette.hairline, width: selected ? 2 : 1),
              ),
            ),
            child: Text(label,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w700, color: selected ? Palette.ink : Palette.muted)),
          ),
        ),
      );
}

class _StatTile extends StatelessWidget {
  const _StatTile(this.value, this.label);

  final String value, label;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(color: const Color(0x0AFFFFFF), borderRadius: BorderRadius.circular(10)),
          child: Column(children: [
            Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Palette.ink)),
            Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: Palette.muted)),
          ]),
        ),
      );
}

class _RankRow extends StatelessWidget {
  const _RankRow(this.entry, {required this.isMe});

  final BoardEntry entry;
  final bool isMe;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
        decoration: BoxDecoration(
          color: isMe ? const Color(0x1FE8A95B) : null,
          borderRadius: BorderRadius.circular(8),
          border: const Border(bottom: BorderSide(color: Palette.hairline)),
        ),
        child: Row(children: [
          SizedBox(
            width: 36,
            child: Text('${entry.rank}',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w800, color: entry.rank <= 3 ? Palette.accent : Palette.muted)),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(Copy.playerName(entry.username, isGuest: entry.guest),
                  overflow: TextOverflow.ellipsis, style: TextStyles.body),
              Text('${_title(entry)} · ${Copy.timesPushed(entry.runs)}',
                  style: const TextStyle(fontSize: 11, color: Palette.muted)),
            ]),
          ),
          Text('${entry.best}m', style: const TextStyle(fontWeight: FontWeight.w800, color: Palette.ink)),
        ]),
      );
}

class _ClimberChip extends StatelessWidget {
  const _ClimberChip(this.climber);

  final LiveClimber climber;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0x1A7BD88F),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0x407BD88F)),
        ),
        child: Text('${climber.name} · ${climber.height}m', style: const TextStyle(fontSize: 12, color: Palette.ink)),
      );
}

/// The title beside a name: the chosen feat's, in the player's language, or
/// else the height's tier.
String _title(BoardEntry e) => switch (e.titleId) {
      final id? when featById(id) != null => Copy.featTitle(featById(id)!),
      _ => e.title ?? Copy.tierName(tierFor(e.best)),
    };
