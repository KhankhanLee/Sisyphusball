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
  ScreenModel({Random? random}) : _random = random ?? Random();

  final Random _random;
  Screen screen = Screen.title;
  Screen _beforeHallOfFame = Screen.title;

  List<int> lastScores = const [0];
  String refrain = '';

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
      case RunEnded(:final mode, :final scores, :final gaveUp):
        lastScores = scores;
        final lines = mode == GameMode.solo && gaveUp.firstOrNull == true ? Copy.gaveUpRefrains : Copy.refrains;
        refrain = lines[_random.nextInt(lines.length)];
        screen = mode == GameMode.versus ? Screen.versusResult : Screen.soloResult;
      case RunRecorded(:final result):
        lastResult = result;
      default:
        return;
    }
    notifyListeners();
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
