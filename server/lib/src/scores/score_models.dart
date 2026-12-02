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
    Set<String>? feats,
    this.title,
    this.streak = 0,
    this.lastDay = 0,
    this.walls = 0,
    this.tz = 0,
  }) : feats = feats ?? {};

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
        feats: {for (final f in j['feats'] as List? ?? const []) f as String},
        title: j['title'] as String?,
        streak: j['streak'] as int? ?? 0,
        lastDay: j['lastDay'] as int? ?? 0,
        walls: j['walls'] as int? ?? 0,
        tz: j['tz'] as int? ?? 0,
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

  /// Feats earned (ids), and the one whose title is shown, if any.
  final Set<String> feats;
  String? title;

  /// Days in a row with a climb, and the last such day (see [dayOf]).
  int streak;
  int lastDay;

  /// Most walls passed in one climb.
  int walls;

  /// The player's time zone (minutes from UTC): days start at their midnight.
  int tz;

  /// The chosen title's text, if any.
  String? get titleText => title == null ? null : featById(title!)?.title;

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
        'feats': feats.toList()..sort(),
        if (title != null) 'title': title,
        'streak': streak,
        'lastDay': lastDay,
        'walls': walls,
        'tz': tz,
      };
}

/// Totals across every player and every climb.
class WorldTotals {
  WorldTotals({this.players = 0, this.runs = 0, this.meters = 0});

  int players;
  int runs;
  int meters;

  /// The last week whose podium has been awarded.
  int closedWeek = 0;

  /// How replayed climbs ended, and the meters climbed in each kind:
  /// for tuning how fast the will drains.
  int willRuns = 0, willMeters = 0, rockRuns = 0, rockMeters = 0;

  Map<String, dynamic> toJson() => {
        'players': players,
        'totalRuns': runs,
        'totalMeters': meters,
        // Every stone that was ever pushed is back at the bottom.
        'stonesAtSummit': 0,
        'endings': {'will': willRuns, 'willMeters': willMeters, 'rock': rockRuns, 'rockMeters': rockMeters},
      };
}

/// A player's place in the world, as shown to that player.
class Standing {
  const Standing({
    this.best = 0,
    this.rank,
    this.runs = 0,
    this.totalMeters = 0,
    this.weekBest = 0,
    this.weekRank,
    this.feats = const {},
    this.title,
    this.streak = 0,
  });

  final int best;
  final int? rank;
  final int runs;
  final int totalMeters;

  /// On this week's mountain.
  final int weekBest;
  final int? weekRank;

  /// Feats earned (ids), the chosen title (a feat id) and days in a row.
  final Set<String> feats;
  final String? title;
  final int streak;

  Map<String, dynamic> toJson() => {
        'feats': feats.toList()..sort(),
        if (title != null) 'title': title,
        'streak': streak,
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
            {
              'rank': i + 1,
              'username': p.username,
              'guest': p.guest,
              'best': p.best,
              'runs': p.runs,
              if (p.titleText != null) 'title': p.titleText,
              if (p.title != null) 'titleId': p.title,
            },
        ],
        'week': {
          'id': week,
          if (weekEndsAt != null) 'endsAt': weekEndsAt!.millisecondsSinceEpoch,
          'top': [
            for (final (i, p) in weekTop.indexed)
              {
                'rank': i + 1,
                'username': p.username,
                'guest': p.guest,
                'best': p.weekBest,
                'runs': p.runs,
                if (p.titleText != null) 'title': p.titleText,
              if (p.title != null) 'titleId': p.title,
              },
          ],
        },
        'stats': totals.toJson(),
      };
}
