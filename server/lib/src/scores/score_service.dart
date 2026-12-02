import 'package:sisyphus_core/sisyphus_core.dart';

import '../auth/identity.dart';
import '../events.dart';
import '../http/http_error.dart';
import '../runs/mountain_calendar.dart';
import 'score_models.dart';
import 'score_repository.dart';

/// The ranking. A [Subject]: every recorded climb announces
/// [LeaderboardChanged], and [PersonalBest] when a record falls.
///
/// Dart serves every request on one event loop and [record] never awaits,
/// so two climbs finishing at the same moment can never interleave.
class ScoreService with Subject<ServerEvent> {
  ScoreService(this._repository, {this.boardSize = 50, MountainCalendar? calendar})
      : calendar = calendar ?? MountainCalendar();

  final ScoreRepository _repository;
  final int boardSize;
  final MountainCalendar calendar;
  List<PlayerRecord>? _ranking; // caches, rebuilt after any change
  (int, List<PlayerRecord>)? _weekRanking; // (week, ranking)

  /// Records a climb on [week]'s mountain (this week's when not given) that
  /// got through [walls] walls. Also returns the feats it earned.
  ({bool isBest, Standing standing, List<String> newFeats}) record(Identity who, int score,
      {int? week, int walls = 0, bool? gaveUp, double? seconds, Object? tz}) {
    _closeFinishedWeeks();
    week ??= calendar.week;
    final time = calendar.now;
    final now = time.millisecondsSinceEpoch;
    final player = _repository.find(who.uid) ?? PlayerRecord(uid: who.uid, username: who.username, guest: who.guest);
    final isBest = score > player.best;
    player
      ..username = who.username
      ..runs += 1
      ..totalMeters += score
      ..lastAt = now;
    if (isBest) {
      player
        ..best = score
        ..bestAt = now;
    }
    if (tz is int && tz >= -12 * 60 && tz <= 14 * 60) player.tz = tz;
    final today = _localDay(time, player.tz);
    if (player.lastDay != today) {
      player
        ..streak = player.lastDay == today - 1 ? player.streak + 1 : 1
        ..lastDay = today;
    }
    if (walls > player.walls) player.walls = walls;
    final before = {...player.feats};
    player.feats.addAll(featsFor(FeatProgress(
      runs: player.runs,
      best: player.best,
      totalMeters: player.totalMeters,
      streak: player.streak,
      walls: player.walls,
    )));
    if (week > player.week || (week == player.week && score > player.weekBest)) {
      player
        ..week = week
        ..weekBest = score
        ..weekBestAt = now;
    }
    final totals = _repository.totals
      ..runs += 1
      ..meters += score;
    if (gaveUp == true) {
      totals
        ..willRuns += 1
        ..willMeters += score;
    } else if (gaveUp == false) {
      totals
        ..rockRuns += 1
        ..rockMeters += score;
    }
    _repository.save(player);
    _forgetRankings();

    final standing = standingOf(who.uid);
    notify(RunFinished(who.username, score, gaveUp: gaveUp, seconds: seconds));
    if (isBest) notify(PersonalBest(who.username, score, standing.rank));
    notify(LeaderboardChanged(leaderboard()));
    return (
      isBest: isBest,
      standing: standing,
      newFeats: [
        for (final f in feats)
          if (player.feats.contains(f.id) && !before.contains(f.id)) f.id
      ]
    );
  }

  /// Gives [uid] the feat [featId] (earned outside a climb, such as carving).
  /// Returns whether it is new.
  bool award(String uid, String featId) {
    final player = _repository.find(uid);
    if (player == null || featById(featId) == null || !player.feats.add(featId)) return false;
    _repository.save(player);
    return true;
  }

  /// Shows the title of [featId] beside [uid]'s name; null shows none.
  Standing chooseTitle(String uid, Object? featId) {
    final player = _repository.find(uid);
    if (player == null) throw HttpError(404, 'climb once first');
    if (featId != null && (featId is! String || !player.feats.contains(featId))) {
      throw HttpError(403, 'earn that title first');
    }
    player.title = featId as String?;
    _repository.save(player);
    _forgetRankings();
    notify(LeaderboardChanged(leaderboard()));
    return standingOf(uid);
  }

  /// Feats [uid] has earned.
  Set<String> featsOf(String uid) => _repository.find(uid)?.feats ?? const {};

  /// Awards the podium of every week that has ended since the last check.
  /// Players' records still hold their best of a finished week until they
  /// climb in the next one, so this runs before anything is recorded.
  void _closeFinishedWeeks() {
    if (!calendar.weekly) return;
    final now = calendar.week;
    final totals = _repository.totals;
    if (totals.closedWeek >= now - 1) return;
    for (var w = totals.closedWeek == 0 ? now - 1 : totals.closedWeek + 1; w < now; w++) {
      final podium = _repository.players.where((p) => p.week == w && p.weekBest > 0).toList()
        ..sort((a, b) {
          final byBest = b.weekBest.compareTo(a.weekBest);
          return byBest != 0 ? byBest : a.weekBestAt.compareTo(b.weekBestAt);
        });
      for (final p in podium.take(3)) {
        if (p.feats.add('podium')) _repository.save(p);
      }
    }
    totals.closedWeek = now - 1;
  }

  /// Shows [uid] as [username] on the board from now on.
  void rename(String uid, String username) {
    final player = _repository.find(uid);
    if (player == null || player.username == username) return;
    player.username = username;
    _repository.save(player);
    _forgetRankings();
    notify(LeaderboardChanged(leaderboard()));
  }

  /// Whether a player other than [uid] already shows [username] (any case).
  bool usernameTakenElsewhere(String username, String uid) {
    final key = username.toLowerCase();
    return _repository.players.any((p) => p.uid != uid && p.username.toLowerCase() == key);
  }

  Leaderboard leaderboard() {
    _closeFinishedWeeks();
    return _board();
  }

  Leaderboard _board() => Leaderboard(
        _ranked.take(boardSize).toList(),
        _repository.totals,
        weekTop: _rankedThisWeek.take(boardSize).toList(),
        week: calendar.week,
        weekEndsAt: calendar.endsAt,
      );

  Standing standingOf(String uid) {
    final p = _repository.find(uid);
    if (p == null) return const Standing();
    int? rankIn(List<PlayerRecord> ranking) {
      final i = ranking.indexWhere((r) => r.uid == uid);
      return i == -1 ? null : i + 1;
    }

    return Standing(
      best: p.best,
      rank: rankIn(_ranked),
      runs: p.runs,
      totalMeters: p.totalMeters,
      weekBest: p.bestOfWeek(calendar.week),
      weekRank: rankIn(_rankedThisWeek),
      feats: p.feats,
      title: p.title,
      streak: p.lastDay >= _localDay(calendar.now, p.tz) - 1 ? p.streak : 0,
    );
  }

  /// The day [time] falls on where the player lives ([tz] minutes from UTC).
  static int _localDay(DateTime time, int tz) => dayOf(time.add(Duration(minutes: tz)));

  void _forgetRankings() {
    _ranking = null;
    _weekRanking = null;
  }

  List<PlayerRecord> get _rankedThisWeek {
    final week = calendar.week;
    final cached = _weekRanking;
    if (cached != null && cached.$1 == week) return cached.$2;
    final ranking = _repository.players.where((p) => p.bestOfWeek(week) > 0).toList()
      ..sort((a, b) {
        final byBest = b.weekBest.compareTo(a.weekBest);
        return byBest != 0 ? byBest : a.weekBestAt.compareTo(b.weekBestAt);
      });
    _weekRanking = (week, ranking);
    return ranking;
  }

  List<PlayerRecord> get _ranked => _ranking ??= _repository.players.where((p) => p.best > 0).toList()
    ..sort((a, b) {
      final byBest = b.best.compareTo(a.best);
      return byBest != 0 ? byBest : a.bestAt.compareTo(b.bestAt); // earlier wins ties
    });
}
