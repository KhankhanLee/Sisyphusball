import 'package:sisyphus_core/sisyphus_core.dart';

import '../auth/identity.dart';
import '../events.dart';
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

  /// Records a climb on [week]'s mountain (this week's when not given).
  ({bool isBest, Standing standing}) record(Identity who, int score, {int? week}) {
    week ??= calendar.week;
    final now = DateTime.now().millisecondsSinceEpoch;
    final player = _repository.find(who.uid) ??
        PlayerRecord(uid: who.uid, username: who.username, guest: who.guest);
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
    if (week > player.week || (week == player.week && score > player.weekBest)) {
      player
        ..week = week
        ..weekBest = score
        ..weekBestAt = now;
    }
    _repository.totals
      ..runs += 1
      ..meters += score;
    _repository.save(player);
    _forgetRankings();

    final standing = standingOf(who.uid);
    if (isBest) notify(PersonalBest(who.username, score, standing.rank));
    notify(LeaderboardChanged(leaderboard()));
    return (isBest: isBest, standing: standing);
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

  Leaderboard leaderboard() => Leaderboard(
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
    );
  }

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
