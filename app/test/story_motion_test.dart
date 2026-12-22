import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sisyphusball/story/story_library.dart';
import 'package:sisyphusball/story/story_script.dart';
import 'package:sisyphusball/ui/screens/story_screen.dart';
import 'package:sisyphusball/ui/story_motion.dart';

Iterable<double> _times(double from, double to) sync* {
  for (var t = from; t < to; t += 0.01) {
    yield t;
  }
}

void main() {
  test('gestures are read from the chapter; unknown ones and ones for nobody are left out', () {
    final beats = Chapter.parse('x', '@hop pip\n@shake right\n@dance pip\n@nod\nPip: Hi').beats;
    final gestures = beats.whereType<Gesture>().map((g) => (g.motion, g.who));
    expect(gestures, [(Motion.hop, 'pip'), (Motion.shake, 'right')]);
  });

  test('breathing only ever lifts a figure a little, and never sinks its feet', () {
    for (final entry in Bearing.people.entries) {
      for (final t in _times(0, 12)) {
        final pose = poseAt(entry.value, time: t, facing: 1, phase: phaseOf(entry.key));
        expect(pose.sy, inInclusiveRange(1, 1 + entry.value.depth + 1e-9), reason: entry.key);
        expect(pose.dy, 0);
      }
    }
  });

  test('every gesture lifts or squashes but never pushes feet below the floor, and settles', () {
    for (final motion in Motion.values) {
      for (final bearing in Bearing.people.values) {
        var lowest = 0.0;
        for (final t in _times(0, 2.5)) {
          final pose = poseAt(bearing, time: 0, facing: 1, motion: motion, since: t);
          expect(pose.dy, lessThanOrEqualTo(0), reason: '$motion');
          lowest = pose.dy < lowest ? pose.dy : lowest;
        }
        final after = poseAt(bearing, time: 0, facing: 1, motion: motion, since: 2.6);
        expect(after.dx.abs() + after.dy.abs() + after.angle.abs(), lessThan(1e-3), reason: '$motion');
        if (motion == Motion.hop) expect(lowest, lessThan(-0.015), reason: 'a hop leaves the ground');
      }
    }
  });

  test('Pip hops higher than Gravel; a shake shudders sideways; a slump lowers the figure', () {
    double peak(String who) =>
        _times(0, 0.4).map((t) => poseAt(Bearing.of(who), time: 0, facing: 1, motion: Motion.hop, since: t).dy).reduce((a, b) => a < b ? a : b);
    expect(peak('pip'), lessThan(peak('gravel')));
    expect(_times(0, 0.3).map((t) => poseAt(const Bearing(), time: 0, facing: 1, motion: Motion.shake, since: t).dx.abs()).reduce((a, b) => a > b ? a : b),
        greaterThan(0.005));
    expect(poseAt(const Bearing(), time: 0, facing: 1, slump: 1).sy, lessThan(0.98));
  });

  testWidgets('@hop lifts Pip off the ground for a moment', (tester) async {
    final library = StoryLibrary();
    await tester.runAsync(library.load);
    final chapter = Chapter.parse('x', '@cast pip Pip\n@right pip\n@hop pip\nPip: It\'s ours!');
    await tester.pumpWidget(MaterialApp(home: StoryScreen(chapter: chapter, library: library, onDone: () {})));
    final pip = find.image(const AssetImage('assets/story/portraits/pip.webp'));
    var highest = double.infinity;
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 15));
      highest = tester.getRect(pip).top < highest ? tester.getRect(pip).top : highest;
    }
    await tester.pump(const Duration(seconds: 3));
    final rest = tester.getRect(pip);
    expect(rest.top - highest, greaterThan(rest.height * 0.03));
  });

  testWidgets('when someone else steps up, the last one walks off first', (tester) async {
    final library = StoryLibrary();
    await tester.runAsync(library.load);
    final chapter = Chapter.parse('x', '@cast pip Pip\n@cast gravel Gravel\n@right pip\nPip: Mine!\n@right gravel\nGravel: Ours.');
    await tester.pumpWidget(MaterialApp(home: StoryScreen(chapter: chapter, library: library, onDone: () {})));
    final pip = find.image(const AssetImage('assets/story/portraits/pip.webp'));
    final gravel = find.image(const AssetImage('assets/story/portraits/gravel.webp'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byType(StoryScreen)); // finish the line
    await tester.tap(find.byType(StoryScreen)); // next line
    await tester.pump(const Duration(milliseconds: 50));
    expect(pip, findsOneWidget, reason: 'still walking off');
    expect(gravel, findsNothing);
    await tester.pump(const Duration(milliseconds: 300));
    expect(pip, findsNothing);
    expect(gravel, findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('with reduced motion, people stand still', (tester) async {
    final library = StoryLibrary();
    await tester.runAsync(library.load);
    final chapter = Chapter.parse('x', '@cast pip Pip\n@right pip\n@hop pip\nPip: It\'s ours!');
    await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
            data: const MediaQueryData(size: Size(800, 600), disableAnimations: true),
            child: StoryScreen(chapter: chapter, library: library, onDone: () {}))));
    final pip = find.image(const AssetImage('assets/story/portraits/pip.webp'));
    await tester.pump(const Duration(seconds: 1));
    final before = tester.getRect(pip);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 150));
      expect(tester.getRect(pip), before);
    }
  });
}
