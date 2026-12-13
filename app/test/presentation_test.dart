import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sisyphus_core/sisyphus_core.dart';
import 'package:sisyphusball/copy.dart';
import 'package:sisyphusball/data/models.dart';
import 'package:sisyphusball/events.dart';
import 'package:sisyphusball/game/game_controller.dart';
import 'package:sisyphusball/models/player_model.dart';
import 'package:sisyphusball/models/presence_model.dart';
import 'package:sisyphusball/models/screen_model.dart';
import 'package:sisyphusball/ui/screens/huds.dart';
import 'package:sisyphusball/ui/screens/opening_screen.dart';

void main() {
  testWidgets('the opening tells the myth line by line; a tap skips to the name, the next begins', (tester) async {
    var done = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: OpeningScreen(onDone: () => done++))));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text(Copy.openingLines.first), findsOneWidget);
    await tester.tap(find.byType(OpeningScreen));
    await tester.pump(const Duration(seconds: 3));
    expect(find.text(Copy.openingLines.first), findsNothing);
    expect(find.textContaining('Sisyphus', findRichText: true), findsOneWidget);
    expect(done, 0);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text(Copy.tapToBegin), findsOneWidget);
    await tester.tap(find.byType(OpeningScreen));
    expect(done, 1);
  });

  testWidgets('a climb past the record says so once, and a new rank too', (tester) async {
    final game = GameController()..start(GameMode.solo);
    game.lanes = [Lane(_Open())];
    final player = PlayerModel()..onEvent(SignedIn(const Player(username: 'me'), const Standing(best: 8)));
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: SoloHud(game: game, player: player, presence: PresenceModel()))));
    game.setPushing(0, true);
    var sawBest = false, sawRank = false;
    for (var i = 0; i < 60 * 4 && game.lanes.first.climber.score < 11; i++) {
      game.tick(1 / 60);
      await tester.pump();
      sawBest |= find.text(Copy.newBestToast).evaluate().isNotEmpty;
      sawRank |= find.text(Copy.newRank(Copy.tierName(tiers[1]))).evaluate().isNotEmpty;
    }
    expect(sawBest, isTrue, reason: 'passed 8 m');
    expect(sawRank, isTrue, reason: 'reached 10 m: ${tiers[1].name}');
  });

  test('a companion speaks after each solo climb: about a crash, a letting go, a record, or a bad streak', () {
    final screens = ScreenModel(random: Random(3));
    void climb({bool gaveUp = false, bool best = false}) {
      screens.onEvent(RunEnded(GameMode.solo, const [5], const [], [gaveUp]));
      screens.onEvent(RunRecorded(RunResult(score: 5, isBest: best)));
    }

    climb();
    expect(screens.companionMood, 'crash');
    climb(gaveUp: true);
    expect(screens.companionMood, 'gaveUp');
    climb();
    expect(screens.companionMood, 'struggling', reason: 'three climbs in a row without a record');
    climb(best: true);
    expect(screens.companionMood, 'best');
    climb();
    expect(screens.companionMood, 'crash', reason: 'a record ends the streak');
    for (final who in ['seorin', 'sea']) {
      for (final mood in ['crash', 'rockfall', 'gate', 'close', 'gaveUp', 'best', 'struggling', 'memory']) {
        expect(Copy.companionLines(who, mood), hasLength(2));
      }
    }
  });
}

/// A mountain with nothing on it.
class _Open extends Mountain {
  @override
  void ensure(double height) {}
}
