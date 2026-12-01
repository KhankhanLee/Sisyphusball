import 'package:sisyphus_core/sisyphus_core.dart';

/// One player's lifetime record.
class PlayerRecord {
  PlayerRecord({
    required this.uid,
    required this.username,
    this.guest = false,
    this.best = 0,
    this.bestAt = 0,
    this.totalMeters = 0,
    this.runs = 0,
    this.lastAt = 0,
    this.week = 0,
    this.weekBest = 0,
    this.weekBestAt = 0,
  });

  factory PlayerRecord.fromJson(Map<String, dynamic> j) => PlayerRecord(
        uid: j['uid'] as String,
        username: j['username'] as String,
        guest: j['guest'] as bool? ?? false,
        best: j['best'] as int? ?? 0,
        bestAt: j['bestAt'] as int? ?? 0,
        totalMeters: j['totalMeters'] as int? ?? 0,
        runs: j['runs'] as int? ?? 0,
        lastAt: j['lastAt'] as int? ?? 0,
        week: j['week'] as int? ?? 0,
        weekBest: j['weekBest'] as int? ?? 0,
        weekBestAt: j['weekBestAt'] as int? ?? 0,
      );

  final String uid;
  String username;
  bool guest;
  int best;
  int bestAt;
  int totalMeters;
  int runs;
  int lastAt;

  /// The best climb on [week]'s mountain (the latest week played).
  int week;
  int weekBest;
  int weekBestAt;

  /// Best on [currentWeek]'s mountain; 0 when not climbed this week.
  int bestOfWeek(int currentWeek) => week == currentWeek ? weekBest : 0;

  Map<String, dynamic> toJson() => {
        'uid': uid,
        'username': username,
        'guest': guest,
        'best': best,
        'bestAt': bestAt,
        'totalMeters': totalMeters,
        'runs': runs,
        'lastAt': lastAt,
        'week': week,
        'weekBest': weekBest,
        'weekBestAt': weekBestAt,
      };
}

/// Totals across every player and every climb.
class WorldTotals {
  WorldTotals({this.players = 0, this.runs = 0, this.meters = 0});

  int players;
  int runs;
  int meters;

  Map<String, dynamic> toJson() => {
        'players': players,
        'totalRuns': runs,
        'totalMeters': meters,
        // Every stone that was ever pushed is back at the bottom.
        'stonesAtSummit': 0,
      };
}

/// A player's place in the world, as shown to that player.
class Standing {
  const Standing({this.best = 0, this.rank, this.runs = 0, this.totalMeters = 0, this.weekBest = 0, this.weekRank});

  final int best;
  final int? rank;
  final int runs;
  final int totalMeters;

  /// On this week's mountain.
  final int weekBest;
  final int? weekRank;

  Map<String, dynamic> toJson() => {
        'best': best,
        'rank': rank,
        'weekBest': weekBest,
        'weekRank': weekRank,
        'runs': runs,
        'totalMeters': totalMeters,
        'tier': tierFor(best).name,
      };
}

/// The public scoreboard: all time, and on this week's mountain.
class Leaderboard {
  const Leaderboard(this.top, this.totals, {this.weekTop = const [], this.week = 0, this.weekEndsAt});

  final List<PlayerRecord> top; // already ranked, best first
  final WorldTotals totals;
  final List<PlayerRecord> weekTop; // ranked by their best this week
  final int week;
  final DateTime? weekEndsAt;

  Map<String, dynamic> toJson() => {
        'top': [
          for (final (i, p) in top.indexed)
            {'rank': i + 1, 'username': p.username, 'guest': p.guest, 'best': p.best, 'runs': p.runs},
        ],
        'week': {
          'id': week,
          if (weekEndsAt != null) 'endsAt': weekEndsAt!.millisecondsSinceEpoch,
          'top': [
            for (final (i, p) in weekTop.indexed)
              {'rank': i + 1, 'username': p.username, 'guest': p.guest, 'best': p.weekBest, 'runs': p.runs},
          ],
        },
        'stats': totals.toJson(),
      };
}
