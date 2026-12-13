import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:sisyphus_core/sisyphus_core.dart';

import '../copy.dart';
import '../data/models.dart';
import '../events.dart';
import '../game/scene.dart';

enum Screen { opening, title, solo, versus, soloResult, versusResult, hallOfFame, shop, feats, storyList, story }

/// Which screen is showing. Navigation follows the game by itself:
/// observes GameController (a run starts or ends) and RunReporter (the
/// server's verdict on the climb that just ended).
class ScreenModel extends ChangeNotifier implements Observer<AppEvent> {
  ScreenModel({Random? random, int Function()? runsSoFar, int Function()? bestSoFar, bool Function()? pastChapterOne})
      : _random = random ?? Random(),
        _runsSoFar = runsSoFar,
        _bestSoFar = bestSoFar,
        _pastChapterOne = pastChapterOne;

  final Random _random;

  /// How many climbs the player had recorded before this one, and their best.
  final int Function()? _runsSoFar, _bestSoFar;

  /// Whether the player has read the end of chapter 1: the companions then
  /// sometimes bring up what happened in it.
  final bool Function()? _pastChapterOne;
  Screen screen = Screen.title;
  Screen _beforeHallOfFame = Screen.title;

  List<int> lastScores = const [0];
  String refrain = '';

  /// Who comments on the last solo climb ('seorin' or 'sea'), on what
  /// ('crash', 'rockfall', 'gate', 'close', 'gaveUp', 'best', 'struggling',
  /// 'memory', 'first'), and which of their lines.
  String companion = 'seorin', companionMood = 'crash';
  int companionLine = 0;

  /// The last solo climb was the player's very first: the result explains
  /// what a fall takes away and what it leaves.
  bool firstClimb = false;
  int _short = 0; // solo climbs in a row that set no record

  /// The recorded result of the last solo climb; null while it is recorded.
  RunResult? lastResult;

  /// Carving words for the last climb: in progress, or done.
  bool carving = false, carved = false;

  void setCarving({required bool carving, bool carved = false}) {
    this.carving = carving;
    this.carved = carved;
    notifyListeners();
  }

  @override
  void onEvent(AppEvent event) {
    switch (event) {
      case RunStarted(:final mode):
        lastResult = null;
        carving = false;
        carved = false;
        screen = mode == GameMode.versus ? Screen.versus : Screen.solo;
      case RunEnded(:final mode, :final scores, :final gaveUp, :final causes):
        lastScores = scores;
        if (mode == GameMode.solo) {
          _short++;
          firstClimb = (_runsSoFar?.call() ?? 1) == 0;
          if (firstClimb) {
            companion = 'seorin'; // the one who says it plainly
            companionMood = 'first';
          } else {
            companion = _random.nextBool() ? 'seorin' : 'sea';
            companionMood = _moodAfter(scores.first, gaveUp: gaveUp.firstOrNull == true, cause: causes.firstOrNull);
          }
          companionLine = _random.nextInt(2);
        }
        final lines = mode == GameMode.solo && gaveUp.firstOrNull == true ? Copy.gaveUpRefrains : Copy.refrains;
        refrain = lines[_random.nextInt(lines.length)];
        screen = mode == GameMode.versus ? Screen.versusResult : Screen.soloResult;
      case RunRecorded(:final result):
        lastResult = result;
        if (result.isBest) {
          _short = 0;
          if (!firstClimb) companionMood = 'best';
        }
      default:
        return;
    }
    notifyListeners();
  }

  /// What the companion talks about after a climb that is not a record
  /// (a record, once the server confirms it, overrides this).
  String _moodAfter(int score, {required bool gaveUp, String? cause}) {
    final best = _bestSoFar?.call() ?? 0;
    if (gaveUp) return 'gaveUp';
    if (best >= 20 && score < best && score >= best * 0.85) return 'close';
    if (cause == 'rockfall' || cause == 'gate') return cause!;
    if (_short % 3 == 0) return 'struggling'; // every third climb in a row without a record
    if ((_pastChapterOne?.call() ?? false) && _random.nextInt(3) == 0) return 'memory';
    return 'crash';
  }

  void showTitle() => _go(Screen.title);

  void openHallOfFame() {
    _beforeHallOfFame = screen;
    _go(Screen.hallOfFame);
  }

  void closeHallOfFame() => _go(_beforeHallOfFame);

  void openShop() => _go(Screen.shop);

  void openFeats() => _go(Screen.feats);

  void openOpening() => _go(Screen.opening);

  void openStoryList() => _go(Screen.storyList);

  /// The chapter being read, and where to go back to afterwards.
  String? chapterId;
  Screen _beforeStory = Screen.title;

  void openChapter(String id) {
    chapterId = id;
    _beforeStory = screen;
    _go(Screen.story);
  }

  void closeChapter() => _go(_beforeStory);

  void _go(Screen next) {
    screen = next;
    notifyListeners();
  }
}
