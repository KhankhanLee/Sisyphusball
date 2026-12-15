import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sisyphusball/data/models.dart';
import 'package:sisyphusball/story/story_library.dart';
import 'package:sisyphusball/story/story_script.dart';
import 'package:sisyphusball/ui/screens/story_screen.dart';

final _chapter = Chapter.parse('01-test', '''
# title: Test
@cast hermes Hermes
@left sisyphe
@right hermes
Hermes: Again?
> The wind stops.
''');

void main() {
  testWidgets('lines type out; a tap finishes one, the next tap moves on; the end calls onDone', (tester) async {
    var done = 0;
    await tester.pumpWidget(MaterialApp(
      home: StoryScreen(chapter: _chapter, library: StoryLibrary(), onDone: () => done++),
    ));
    expect(find.text('Hermes'), findsOneWidget); // name tag
    // the whole line is laid out at once; what is not typed yet is see-through
    String typed() {
      final span = tester.widget<RichText>(find.descendant(of: find.text('Again?'), matching: find.byType(RichText))).text
          as TextSpan;
      return (span.children!.first as TextSpan).children!.first.toPlainText();
    }

    expect(typed(), isNot('Again?'), reason: 'still typing');
    await tester.tap(find.byType(StoryScreen));
    await tester.pump();
    expect(typed(), 'Again?');
    await tester.tap(find.byType(StoryScreen));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('The wind stops.'), findsOneWidget);
    expect(find.text('sisyphe'), findsOneWidget, reason: 'a silhouette until the portrait exists');
    expect(done, 0);
    await tester.tap(find.byType(StoryScreen)); // the last line is fully shown: this ends it
    expect(done, 1);
  });

  testWidgets('Skip ends the chapter', (tester) async {
    var done = 0;
    await tester.pumpWidget(MaterialApp(
      home: StoryScreen(chapter: _chapter, library: StoryLibrary(), onDone: () => done++),
    ));
    await tester.tap(find.textContaining('Skip'));
    expect(done, 1);
    await tester.pump(const Duration(seconds: 2));
  });

  test('chapters open with the climb and are remembered once read', () async {
    SharedPreferences.setMockInitialValues({});
    final library = StoryLibrary()
      ..chapters = [
        Chapter.parse('01', '# unlock: start\nHi'),
        Chapter.parse('02', '# unlock: best 10\nHi'),
        Chapter.parse('03', '# unlock: feat wall\nHi'),
      ];
    expect(library.unread(const Standing()).map((c) => c.id), ['01']);
    expect(library.unread(const Standing(best: 12, feats: {'wall'})).map((c) => c.id), ['01', '02', '03']);
    await library.markRead(library.chapters.first);
    expect(library.unread(const Standing(best: 12)).map((c) => c.id), ['02']);
  });

  testWidgets('an expression (sisyphe-smile) is the same person: she lights up when she speaks', (tester) async {
    final chapter = Chapter.parse('x', '@cast sisyphe Sisyphe\n@cast hermes Hermes\n@left sisyphe-smile\n@right hermes\nSisyphe: Hello.');
    await tester.pumpWidget(MaterialApp(home: StoryScreen(chapter: chapter, library: StoryLibrary(), onDone: () {})));
    final opacities = tester.widgetList<AnimatedOpacity>(find.byType(AnimatedOpacity)).map((o) => o.opacity).toList();
    expect(opacities, [1, 0.4]);
    await tester.pump(const Duration(seconds: 2));
  });
}
