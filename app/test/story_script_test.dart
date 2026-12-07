import 'package:flutter_test/flutter_test.dart';
import 'package:sisyphusball/story/story_script.dart';

const _source = '''
# title: The Verdict
# unlock: best 10
@cast hermes 헤르메스
@cast sisyphe 시시페
// comments and blank lines are ignored

@bg night-mountain
@left sisyphe
@right hermes
헤르메스: 또 올라가는 거야?
시시페: 내려올 걸 알면서도.
> 바람이 멈췄다.
@panel verdict-1
Narration without a marker.
@panel -
@right -
Thanatos: Unbind me.
''';

void main() {
  test('a chapter is parsed from plain text', () {
    final c = Chapter.parse('01-verdict', _source);
    expect(c.title, 'The Verdict');
    expect(c.unlock, isA<BestUnlock>());
    expect(c.cast, {'hermes': '헤르메스', 'sisyphe': '시시페'});
    final beats = c.beats;
    expect(beats[0], isA<SetBackground>().having((b) => b.name, 'name', 'night-mountain'));
    expect(beats[1], isA<SetPortrait>().having((b) => b.left, 'left', true).having((b) => b.castId, 'id', 'sisyphe'));
    expect(beats[3], isA<Say>().having((b) => b.castId, 'cast', 'hermes').having((b) => b.text, 'text', '또 올라가는 거야?'));
    expect(beats[5], isA<Narrate>().having((b) => b.text, 'text', '바람이 멈췄다.'));
    expect(beats[6], isA<ShowPanel>().having((b) => b.name, 'name', 'verdict-1'));
    expect(beats[7], isA<Narrate>());
    expect(beats[8], isA<ShowPanel>().having((b) => b.name, 'name', isNull));
    expect(beats[9], isA<SetPortrait>().having((b) => b.castId, 'id', isNull));
    expect(beats[10], isA<Say>().having((b) => b.castId, 'cast', 'thanatos'));
  });

  test('unlock rules', () {
    bool open(String rule, {int runs = 0, int best = 0, Set<String> feats = const {}}) =>
        Unlock.parse(rule).isOpen(runs: runs, best: best, feats: feats);
    expect(open('start'), isTrue);
    expect(open('runs 1'), isFalse);
    expect(open('runs 1', runs: 1), isTrue);
    expect(open('best 10', best: 9), isFalse);
    expect(open('best 10', best: 10), isTrue);
    expect(open('feat wall', feats: {'wall'}), isTrue);
    expect(open('nonsense'), isTrue, reason: 'an unknown rule opens from the start');
    expect(Unlock.parse('total 300').isOpen(runs: 9, best: 99, feats: const {}, total: 299), isFalse);
    expect(Unlock.parse('total 300').isOpen(runs: 9, best: 99, feats: const {}, total: 300), isTrue,
        reason: 'lifetime meters: they never reset');
  });
}
