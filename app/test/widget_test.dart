import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sisyphusball/app_services.dart';
import 'package:sisyphusball/copy.dart';
import 'package:sisyphusball/data/models.dart';
import 'package:sisyphusball/events.dart';
import 'package:sisyphusball/game/game_controller.dart';
import 'package:sisyphusball/main.dart';
import 'package:sisyphusball/models/screen_model.dart';
import 'package:sisyphusball/ui/screens/hall_of_fame_screen.dart';

AppServices offlineServices() => AppServices(askGuestName: () async => 'tester', authStrategies: const []);

Finder button(String label) => find.textContaining(label, findRichText: true);

void main() {
  testWidgets('title screen is in English and offers every mode', (tester) async {
    await tester.pumpWidget(MaterialApp(home: GameShell(services: offlineServices())));
    expect(find.textContaining('Sisyphus', findRichText: true), findsOneWidget);
    expect(button(Copy.playSolo), findsOneWidget);
    expect(button(Copy.playVersus), findsOneWidget);
    expect(button(Copy.hallOfFame), findsOneWidget);
    expect(find.text(Copy.tagline), findsOneWidget);
  });

  testWidgets('2P: holding the left half pushes only player 1', (tester) async {
    final s = offlineServices();
    await tester.pumpWidget(MaterialApp(home: GameShell(services: s)));
    await tester.tap(button(Copy.playVersus));
    await tester.pump();
    expect(s.game.mode, GameMode.versus);
    expect(s.screens.screen, Screen.versus, reason: 'navigation follows RunStarted');

    final size = tester.getSize(find.byType(GameShell));
    final finger = await tester.startGesture(Offset(size.width * 0.25, size.height / 2));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await finger.up();
    expect(s.game.lanes[0].climber.y, greaterThan(0));
    expect(s.game.lanes[1].climber.y, 0);
  });

  testWidgets('Hall of Fame opens and returns', (tester) async {
    final s = offlineServices();
    await tester.pumpWidget(MaterialApp(home: GameShell(services: s)));
    await tester.tap(button(Copy.hallOfFame));
    await tester.pump();
    expect(find.text(Copy.emptyWeek), findsOneWidget, reason: 'opens on this week\'s mountain');
    await tester.tap(find.text(Copy.allTime));
    await tester.pump();
    expect(find.text(Copy.emptyBoard), findsOneWidget);
    await tester.tap(button(Copy.back));
    await tester.pump();
    expect(s.screens.screen, Screen.title);
  });

  testWidgets('the weekly board shows this week\'s bests and when the mountain changes', (tester) async {
    final s = offlineServices();
    s.leaderboard.onEvent(BoardUpdated(
      const [BoardEntry(rank: 1, username: 'old_hand', best: 300)],
      const WorldStats(players: 2),
      WeekBoard(
        top: const [BoardEntry(rank: 1, username: 'newcomer', best: 42)],
        endsAt: DateTime.utc(2026, 12, 7),
      ),
    ));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: HallOfFameScreen(
          leaderboard: s.leaderboard,
          presence: s.presence,
          me: 'newcomer',
          onBack: () {},
          now: () => DateTime.utc(2026, 12, 4, 21, 30),
        ),
      ),
    ));
    expect(find.text('42m'), findsOneWidget);
    expect(find.text('300m'), findsNothing);
    expect(find.text(Copy.newMountainIn(const Duration(days: 2, hours: 2, minutes: 30))), findsOneWidget);
    expect(find.textContaining('2d 2h'), findsOneWidget);
    await tester.tap(find.text(Copy.allTime));
    await tester.pump();
    expect(find.text('300m'), findsOneWidget);
  });

  testWidgets('the carvings tab lists the newest first and reports others\' words, not your own', (tester) async {
    final s = offlineServices();
    final reported = <String?>[];
    Future<void> show({bool canReport = true}) => tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: HallOfFameScreen(
              leaderboard: s.leaderboard,
              presence: s.presence,
              me: 'me',
              carvings: const [
                Carving(username: 'someone', height: 12, text: 'Older words', ref: 'a1'),
                Carving(username: 'me', height: 30, text: 'My words', ref: 'b2'),
              ],
              onReport: canReport ? (c) => reported.add(c.ref) : null,
              onBack: () {},
            ),
          ),
        ));
    await show();
    await tester.tap(find.text(Copy.carvingsTab));
    await tester.pump();
    expect(tester.getTopLeft(find.text('“My words”')).dy, lessThan(tester.getTopLeft(find.text('“Older words”')).dy));
    expect(find.byTooltip(Copy.report), findsOneWidget, reason: 'never on your own');
    await tester.tap(find.byTooltip(Copy.report));
    expect(reported, ['a1']);

    await show(canReport: false); // a guest
    expect(find.byTooltip(Copy.report), findsNothing);
  });
}
