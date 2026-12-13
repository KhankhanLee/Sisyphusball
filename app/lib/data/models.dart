/// Plain data received from the server.
library;

class ServerSettings {
  const ServerSettings(
      {required this.sandbox,
      required this.allowGuests,
      required this.seed,
      this.carvePrice,
      this.nicknames = false,
      this.shop = false,
      this.week = 0,
      this.weekEndsAt,
      this.mountainVersion = 1});

  ServerSettings.fromJson(Map<String, dynamic> j)
      : sandbox = j['sandbox'] as bool? ?? true,
        allowGuests = j['allowGuest'] as bool? ?? false,
        seed = j['seed'] as int,
        carvePrice = (j['carvePrice'] as num?)?.toDouble(),
        nicknames = j['nicknames'] as bool? ?? false,
        shop = j['shop'] as bool? ?? false,
        week = j['week'] as int? ?? 0,
        mountainVersion = j['mountainVersion'] as int? ?? 1,
        weekEndsAt = _time(j['weekEndsAt']);

  final bool sandbox;
  final bool allowGuests;

  /// This week's mountain.
  final int seed;
  final int week;

  /// Which kind of mountain this week's is (see latestMountainVersion).
  final int mountainVersion;

  /// When a new mountain replaces it; null if it never changes.
  final DateTime? weekEndsAt;

  bool isStale(DateTime now) => weekEndsAt != null && !now.isBefore(weekEndsAt!);

  /// What carving words into the mountain costs, in π; null when the server
  /// does not take payments.
  final double? carvePrice;

  /// Pi players choose a nickname instead of showing their Pi username.
  final bool nicknames;

  /// Skins can be bought with Pi here.
  final bool shop;
}

class Player {
  const Player({required this.username, this.guest = false, this.needsNickname = false});

  Player.fromJson(Map<String, dynamic> j)
      : username = j['username'] as String,
        guest = j['guest'] as bool? ?? false,
        needsNickname = j['needsNickname'] as bool? ?? false;

  /// The name everyone sees: the nickname once chosen, else the Pi username.
  final String username;
  final bool guest;

  /// The server asks this Pi player to choose a nickname first.
  final bool needsNickname;
}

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

  Standing.fromJson(Map<String, dynamic> j)
      : best = j['best'] as int? ?? 0,
        rank = j['rank'] as int?,
        runs = j['runs'] as int? ?? 0,
        totalMeters = j['totalMeters'] as int? ?? 0,
        weekBest = j['weekBest'] as int? ?? 0,
        weekRank = j['weekRank'] as int?,
        feats = {for (final f in j['feats'] as List? ?? const []) f as String},
        title = j['title'] as String?,
        streak = j['streak'] as int? ?? 0;

  final int best;
  final int? rank;
  final int runs;
  final int totalMeters;

  /// On this week's mountain.
  final int weekBest;
  final int? weekRank;

  /// Feats earned (ids), the one whose title is shown, and days in a row.
  final Set<String> feats;
  final String? title;
  final int streak;
}

DateTime? _time(Object? ms) => ms is int ? DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true) : null;

/// This week's ranking: everyone's best on this week's mountain.
class WeekBoard {
  const WeekBoard({this.top = const [], this.endsAt});

  WeekBoard.fromJson(Map<String, dynamic> j)
      : top = [for (final e in j['top'] as List? ?? const []) BoardEntry.fromJson(e as Map<String, dynamic>)],
        endsAt = _time(j['endsAt']);

  final List<BoardEntry> top;
  final DateTime? endsAt;
}

class WorldStats {
  const WorldStats({this.players = 0, this.totalRuns = 0, this.totalMeters = 0});

  WorldStats.fromJson(Map<String, dynamic> j)
      : players = j['players'] as int? ?? 0,
        totalRuns = j['totalRuns'] as int? ?? 0,
        totalMeters = j['totalMeters'] as int? ?? 0;

  final int players;
  final int totalRuns;
  final int totalMeters;
}

class BoardEntry {
  const BoardEntry(
      {required this.rank,
      required this.username,
      this.guest = false,
      required this.best,
      this.runs = 0,
      this.title,
      this.titleId});

  BoardEntry.fromJson(Map<String, dynamic> j)
      : rank = j['rank'] as int,
        username = j['username'] as String,
        guest = j['guest'] as bool? ?? false,
        best = j['best'] as int,
        runs = j['runs'] as int? ?? 0,
        title = j['title'] as String?,
        titleId = j['titleId'] as String?;

  final int rank;
  final String username;
  final bool guest;
  final int best;
  final int runs;

  /// The title shown beside the name, if one is chosen (in English), and
  /// the feat it comes from.
  final String? title;
  final String? titleId;
}

class LiveClimber {
  const LiveClimber({required this.id, required this.name, required this.height, this.x = 0.5});

  LiveClimber.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        name = j['name'] as String,
        height = j['height'] as int,
        x = (j['x'] as num?)?.toDouble() ?? 0.5;

  /// Short prefix of the run id; lets a client recognise its own run.
  final String id;
  final String name;
  final int height;

  /// Across the path: 0 left wall, 1 right wall.
  final double x;
}

/// What became of one finished solo climb.
class RunResult {
  const RunResult(
      {required this.score, this.isBest = false, this.standing, this.stats, this.error, this.newFeats = const []});

  final int score;

  /// Feats this climb earned (ids).
  final List<String> newFeats;
  final bool isBest;
  final Standing? standing;
  final WorldStats? stats;

  /// Set when the climb could not be recorded.
  final String? error;
}

/// Words a player paid to leave on the mountain.
class Carving {
  const Carving({required this.username, required this.height, required this.text, this.ref});

  Carving.fromJson(Map<String, dynamic> j)
      : username = j['username'] as String,
        height = j['height'] as int,
        text = j['text'] as String,
        ref = j['ref'] as String?;

  final String username;
  final int height;
  final String text;

  /// The server's handle for reporting it.
  final String? ref;
}

/// The week's best verified climb, played back beside the player's own.
class GhostRun {
  const GhostRun(
      {required this.username,
      required this.score,
      required this.seed,
      this.version = 1,
      required this.frames,
      required this.inputs});

  GhostRun.fromJson(Map<String, dynamic> j)
      : username = j['username'] as String,
        score = j['score'] as int,
        seed = j['seed'] as int,
        version = j['version'] as int? ?? 1,
        frames = j['frames'] as int,
        inputs = (j['inputs'] as List).cast<int>();

  final String username;
  final int score;
  final int seed;
  final int version;
  final int frames;
  final List<int> inputs;
}
