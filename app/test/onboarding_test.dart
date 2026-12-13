import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sisyphusball/copy.dart';
import 'package:sisyphusball/data/models.dart';
import 'package:sisyphusball/events.dart';
import 'package:sisyphusball/game/game_controller.dart';
import 'package:sisyphusball/models/goals.dart';
import 'package:sisyphusball/models/screen_model.dart';
import 'package:sisyphusball/story/story_library.dart';
import 'package:sisyphusball/story/story_script.dart';
import 'package:sisyphusball/ui/screens/solo_result_screen.dart';

void main() {
  test('the very first climb ends with Seorin saying what a fall takes and leaves', () {
    var runs = 0;
    final screens = ScreenModel(random: Random(1), runsSoFar: () => runs);
    screens.onEvent(RunEnded(GameMode.solo, const [9], const [], const [false]));
    expect(screens.firstClimb, isTrue);
    expect((screens.companion, screens.companionMood), ('seorin', 'first'));
    screens.onEvent(const RunRecorded(RunResult(score: 9, isBest: true)));
    expect(screens.companionMood, 'first', reason: 'the first climb is always a best; the lesson matters more');

    runs = 1;
    screens.onEvent(RunEnded(GameMode.solo, const [4], const [], const [false]));
    expect(screens.firstClimb, isFalse);
    expect(screens.companionMood, isNot('first'));
    expect(Copy.companionLines('seorin', 'first'), isNotEmpty);
  });

  test('goals walk a new player through the early feats, then stop', () {
    expect(nextGoalFeat(const Standing()), 'wall');
    expect(nextGoalFeat(const Standing(feats: {'wall'})), 'hundred');
    expect(nextGoalFeat(const Standing(feats: {'wall', 'hundred'})), 'two-hundred');
    expect(nextGoalFeat(const Standing(feats: {'wall', 'hundred', 'two-hundred'})), isNull);
  });

  test('the total distance says how far the next chapter is', () {
    final library = StoryLibrary()
      ..chapters = [
        Chapter.parse('00', '# unlock: start\nHi'),
        Chapter.parse('01', '# unlock: total 300\nHi'),
        Chapter.parse('02', '# unlock: total 400\nHi'),
      ];
    expect(library.metersToNextChapter(const Standing(totalMeters: 120)), 180);
    expect(library.metersToNextChapter(const Standing(totalMeters: 350)), 50);
    expect(library.metersToNextChapter(const Standing(totalMeters: 400)), isNull);
  });

  group('what stays', () {
    Widget screen({RunResult? result, bool first = false}) => MaterialApp(
          home: Scaffold(
            body: SoloResultScreen(
              score: 12,
              result: result,
              standing: const Standing(best: 12, runs: 3, totalMeters: 140),
              players: 1,
              refrain: '',
              onAgain: () {},
              onHallOfFame: () {},
              onHome: () {},
              firstClimb: first,
              nextChapterIn: 160,
              goalFeat: 'wall',
            ),
          ),
        );

    testWidgets('the total arrives with this climb once the server has counted it', (tester) async {
      await tester.pumpWidget(screen());
      await tester.pumpAndSettle();
      expect(find.text('140m'), findsOneWidget);
      expect(find.text('+12m'), findsNothing, reason: 'not counted yet');

      await tester.pumpWidget(screen(result: const RunResult(score: 12, standing: Standing(runs: 3, totalMeters: 140))));
      await tester.pumpAndSettle();
      expect(find.text('140m'), findsOneWidget);
      expect(find.text('+12m'), findsOneWidget);
      expect(find.text(Copy.nextChapterIn(160)), findsOneWidget);
      expect(find.text(Copy.goal('wall')), findsOneWidget);
      expect(find.text(Copy.totalNeverFalls), findsOneWidget);
    });

    testWidgets('the first climb explains it', (tester) async {
      await tester.pumpWidget(screen(first: true));
      await tester.pumpAndSettle();
      expect(find.text(Copy.firstFallLesson), findsOneWidget);
      expect(find.text(Copy.totalNeverFalls), findsNothing);
    });
  });

  test('the companion talks about what just happened: the rock that fell, the wall, a near record, the story', () {
    var pastChapterOne = false;
    final screens = ScreenModel(
        random: Random(4), runsSoFar: () => 5, bestSoFar: () => 100, pastChapterOne: () => pastChapterOne);
    String after(int score, {String? cause, bool gaveUp = false}) {
      screens.onEvent(RunEnded(GameMode.solo, [score], const [], [gaveUp], [cause]));
      screens.onEvent(RunRecorded(RunResult(score: score)));
      return screens.companionMood;
    }

    expect(after(40, cause: 'rockfall'), 'rockfall');
    expect(after(40, cause: 'gate'), 'gate');
    expect(after(90, cause: 'rock'), 'close', reason: 'within 15% of the best');
    expect(after(90, gaveUp: true), 'gaveUp');
    pastChapterOne = true;
    final moods = {for (var i = 0; i < 30; i++) after(10, cause: 'rock')};
    expect(moods, containsAll(['memory', 'struggling']));
  });
}
