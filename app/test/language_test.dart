import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sisyphus_core/sisyphus_core.dart';
import 'package:sisyphusball/copy.dart';
import 'package:sisyphusball/models/language_model.dart';
import 'package:sisyphusball/models/leaderboard_model.dart';
import 'package:sisyphusball/models/player_model.dart';
import 'package:sisyphusball/ui/screens/title_screen.dart';

void main() {
  tearDown(() => Copy.lang = Lang.en);

  test('Korean phones start in Korean, others in English; a choice is remembered', () async {
    SharedPreferences.setMockInitialValues({});
    await LanguageModel(deviceLanguage: () => 'ko').load();
    expect(Copy.lang, Lang.ko);
    await LanguageModel(deviceLanguage: () => 'fr').load();
    expect(Copy.lang, Lang.en);
    await LanguageModel(deviceLanguage: () => 'fr').toggle();
    expect(Copy.lang, Lang.ko);
    await LanguageModel(deviceLanguage: () => 'en').load();
    expect(Copy.lang, Lang.ko, reason: 'the saved choice wins over the device');
  });

  test('every tier, feat, skin and character has Korean words', () {
    Copy.lang = Lang.ko;
    final hangul = RegExp(r'[가-힣]');
    for (final t in tiers) {
      expect(Copy.tierName(t), matches(hangul), reason: t.name);
      expect(Copy.tierMotto(t), matches(hangul), reason: t.motto);
    }
    for (final f in feats) {
      expect(Copy.featTitle(f), matches(hangul), reason: f.id);
      expect(Copy.featGoal(f), matches(hangul), reason: f.id);
    }
    for (final s in skins) {
      expect(Copy.skinName(s), matches(hangul), reason: s.id);
      expect(Copy.skinBlurb(s), matches(hangul), reason: s.id);
    }
    for (final c in characters) {
      expect(Copy.characterName(c), matches(hangul));
    }
    expect(Copy.refrains, hasLength(refrains.length));
    expect(Copy.gaveUpRefrains.every(hangul.hasMatch), isTrue);
  });

  testWidgets('the title screen switches language', (tester) async {
    tester.view
      ..physicalSize = const Size(500, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var lang = Lang.en;
    Widget screen() => MaterialApp(
          home: Scaffold(
            body: TitleScreen(
              player: PlayerModel(),
              leaderboard: LeaderboardModel(),
              onSolo: () {},
              onVersus: () {},
              onHallOfFame: () {},
              onOpenPage: (_) {},
              onToggleLanguage: () => lang = lang == Lang.en ? Lang.ko : Lang.en,
            ),
          ),
        );
    await tester.pumpWidget(screen());
    expect(find.text('Hall of Fame'), findsOneWidget);
    await tester.tap(find.text(Copy.languageLink));
    expect(lang, Lang.ko);
    Copy.lang = lang;
    await tester.pumpWidget(screen());
    expect(find.text(Copy.keepWords('명예의 전당')), findsOneWidget);
    expect(find.text(Copy.keepWords('언어: 한국어')), findsOneWidget);
  });

  test('Korean words are kept whole: lines may break only at spaces', () {
    final kept = Copy.keepWords('다시 가자. Push 1m');
    expect(kept, '다\u2060시 가\u2060자\u2060. Push 1m', reason: 'English and numbers are left alone');
    expect(kept.replaceAll('\u2060', ''), '다시 가자. Push 1m');
    expect(Copy.keepWords('첫 줄\n둘째 줄'), '첫 줄\n둘\u2060째 줄');
  });
}
