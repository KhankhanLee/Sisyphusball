import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sisyphus_core/sisyphus_core.dart';
import 'package:sisyphusball/copy.dart';
import 'package:sisyphusball/data/models.dart';
import 'package:sisyphusball/ui/screens/feats_screen.dart';

void main() {
  testWidgets('earned feats can be shown as a title; locked ones say what it takes', (tester) async {
    tester.view
      ..physicalSize = const Size(500, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final chosen = <String?>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: FeatsScreen(
          standing: const Standing(feats: {'first-climb', 'wall'}, title: 'wall', streak: 4),
          signedIn: true,
          onChoose: chosen.add,
          onBack: () {},
        ),
      ),
    ));
    expect(find.text('2 / ${feats.length}'), findsOneWidget);
    expect(find.text(Copy.streak(4)), findsOneWidget);
    expect(find.text(Copy.shown), findsOneWidget); // the wall title
    expect(find.text(Copy.show), findsOneWidget); // first-climb can be shown
    expect(find.text(featById('total-1000')!.goal), findsOneWidget);
    expect(find.text(Copy.unlocks('Dust')), findsOneWidget);

    await tester.tap(find.text(Copy.show));
    await tester.tap(find.text(Copy.noTitle));
    expect(chosen, ['first-climb', null]);
  });
}
