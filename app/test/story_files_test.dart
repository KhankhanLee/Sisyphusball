import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sisyphusball/story/story_script.dart';

/// Every chapter in assets/story: it parses, every speaker is in its cast,
/// and its English and Korean versions match line for line in everything
/// but the words.
void main() {
  final dir = Directory('assets/story');
  final files = dir.listSync().whereType<File>().where((f) => f.path.endsWith('.txt')).toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  test('there is a prologue and chapter one, in English and Korean', () {
    final names = files.map((f) => f.uri.pathSegments.last).toList();
    expect(names, contains('00-prologue.en.txt'));
    expect(names, contains('00-prologue.ko.txt'));
    expect(names.where((n) => n.startsWith('01-')), hasLength(10));
  });

  for (final f in files) {
    final name = f.uri.pathSegments.last;
    test('$name: speakers are cast, the scene opens with a title and an unlock', () {
      final source = f.readAsStringSync();
      final c = Chapter.parse(name, source);
      expect(c.title, isNot(name), reason: 'has a # title');
      expect(source, contains('# unlock:'));
      expect(c.beats.whereType<Say>(), isNotEmpty);
      for (final say in c.beats.whereType<Say>()) {
        expect(c.cast.containsKey(say.castId), isTrue, reason: '"${say.speaker}" is not in the cast of $name');
      }
      for (final p in c.beats.whereType<SetPortrait>()) {
        if (p.castId != null) expect(c.cast.containsKey(p.castId), isTrue, reason: '${p.castId} in $name');
      }
    });
  }

  for (final en in files.where((f) => f.path.endsWith('.en.txt'))) {
    final name = en.uri.pathSegments.last;
    test('$name and its Korean version have the same staging and the same number of lines', () {
      final ko = File(en.path.replaceAll('.en.txt', '.ko.txt'));
      expect(ko.existsSync(), isTrue);
      List<String> staging(File f) => [
            for (final line in f.readAsLinesSync().map((l) => l.trim()))
              if (line.startsWith('@') && !line.startsWith('@cast')) line
              else if (line.startsWith('# unlock')) line
          ];
      expect(staging(ko), staging(en));
      final a = Chapter.parse('en', en.readAsStringSync()).beats, b = Chapter.parse('ko', ko.readAsStringSync()).beats;
      expect(b.length, a.length);
      for (var i = 0; i < a.length; i++) {
        expect(b[i].runtimeType, a[i].runtimeType, reason: 'beat $i');
        if (a[i] is Say) expect((b[i] as Say).castId, (a[i] as Say).castId, reason: 'beat $i speaker');
      }
    });
  }
}
