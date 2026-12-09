import 'package:sisyphus_core/sisyphus_core.dart';
import 'package:sisyphus_server/sisyphus_server.dart';
import 'package:test/test.dart';

void main() {
  const alice = Identity(uid: 'a', username: 'alice');
  const bob = Identity(uid: 'b', username: 'bob');
  const carol = Identity(uid: 'c', username: 'carol');
  const dave = Identity(uid: 'd', username: 'dave');

  late DateTime now;
  late MountainCalendar calendar;
  late ScoreService scores;

  setUp(() {
    now = DateTime.utc(2026, 12, 2, 10);
    calendar = MountainCalendar(clock: () => now);
    scores = ScoreService(InMemoryScoreRepository(), calendar: calendar);
  });

  test('a climb earns feats once, and says which are new', () {
    expect(scores.record(alice, 12).newFeats, ['first-climb']);
    expect(scores.record(alice, 15).newFeats, isEmpty);
    expect(scores.record(alice, 104, walls: 3).newFeats, ['wall', 'hundred']);
    expect(scores.standingOf('a').feats, {'first-climb', 'wall', 'hundred'});
  });

  test('climbing on consecutive days builds a streak; a missed day starts it over', () {
    for (var day = 0; day < 7; day++) {
      final r = scores.record(alice, 5);
      expect(scores.standingOf('a').streak, day + 1);
      if (day == 2) expect(r.newFeats, ['streak-3']);
      if (day == 6) expect(r.newFeats, ['streak-7']);
      scores.record(alice, 5); // twice a day counts once
      now = now.add(const Duration(days: 1));
    }
    expect(scores.standingOf('a').streak, 7, reason: 'still today+1: not broken yet');
    now = now.add(const Duration(days: 1));
    expect(scores.standingOf('a').streak, 0, reason: 'a whole day missed');
    scores.record(alice, 5);
    expect(scores.standingOf('a').streak, 1);
  });

  test('the top three of a finished week earn the podium', () {
    scores.record(alice, 40);
    scores.record(bob, 30);
    scores.record(carol, 20);
    scores.record(dave, 10);
    now = now.add(const Duration(days: 7));
    scores.leaderboard(); // the first look at the new week closes the old one
    for (final (uid, podium) in [('a', true), ('b', true), ('c', true), ('d', false)]) {
      expect(scores.featsOf(uid).contains('podium'), podium, reason: uid);
    }
    scores.record(dave, 99); // a new week: nothing more for last week
    expect(scores.featsOf('d').contains('podium'), isFalse);
  });

  test('a title can be shown only once earned, and shows on the board', () {
    scores.record(alice, 12);
    expect(() => scores.chooseTitle('a', 'hundred'), throwsA(isA<HttpError>()));
    scores.chooseTitle('a', 'first-climb');
    final top = scores.leaderboard().toJson()['top'] as List;
    expect(top.single['title'], featById('first-climb')!.title);
    expect(top.single['titleId'], 'first-climb', reason: 'so clients can show it in their language');
    scores.chooseTitle('a', null);
    expect((scores.leaderboard().toJson()['top'] as List).single.containsKey('title'), isFalse);
  });

  test('carving is awarded from outside a climb', () {
    scores.record(alice, 12);
    expect(scores.award('a', 'carver'), isTrue);
    expect(scores.award('a', 'carver'), isFalse);
    expect(scores.award('a', 'no-such-feat'), isFalse);
  });

  test('earned skins are worn only by those who earned them, and never sold', () async {
    final looks = LookService(LookStore(), featsOf: scores.featsOf);
    final dust = skins.firstWhere((s) => s.unlockedBy == 'total-1000');
    await expectLater(looks.equip(alice, dust.characterId, dust.id), throwsA(isA<HttpError>()));
    for (var i = 0; i < 10; i++) {
      scores.record(alice, 100);
    }
    expect(looks.stateOf('a')['owned'], contains(dust.id));
    final state = await looks.equip(alice, dust.characterId, dust.id);
    expect(state['look']['skin'], dust.id);
    expect(() => looks.order(alice, 0, {'skin': dust.id}), throwsA(isA<HttpError>()));
  });

  test('a run reports how many walls it got through', () {
    final runs = RunRegistry(tick: const Duration(hours: 1));
    final seed = calendar.seed;
    final id = runs.start(alice, seed: seed);
    final m = Mountain(seed)..ensure(150);
    final firstWall = m.obstacles.whereType<Gate>().first.y;
    expect(runs.finish(id, alice, 0).walls, 0);
    final id2 = runs.start(alice, seed: seed);
    // plausibility allows only a few meters this fast, so check the helper directly
    expect(wallsBelow(m, firstWall.ceil() + 1), 1);
    runs.finish(id2, alice, 1);
    runs.dispose();
  });

  test('how climbs end is counted, for tuning the will', () {
    final events = <ServerEvent>[];
    scores.attach(CallbackObserver(events.add));
    scores.record(alice, 30, gaveUp: true, seconds: 41);
    scores.record(alice, 12, gaveUp: false, seconds: 9);
    scores.record(bob, 5); // not replayed
    final endings = scores.leaderboard().totals.toJson()['endings'];
    expect(endings, {'will': 1, 'willMeters': 30, 'rock': 1, 'rockMeters': 12});
    expect(events.whereType<RunFinished>().map((e) => e.gaveUp), [true, false, null]);
  });

  test('a streak counts days where the player lives', () {
    const kst = 9 * 60; // Korea, UTC+9
    now = DateTime.utc(2026, 12, 2, 14); // 23:00 in Seoul
    scores.record(alice, 5, tz: kst);
    now = DateTime.utc(2026, 12, 2, 23); // 08:00 the next day in Seoul, still Dec 2 in UTC
    scores.record(alice, 5, tz: kst);
    expect(scores.standingOf('a').streak, 2, reason: 'two Seoul days in a row');
    scores.record(bob, 5, tz: 99999); // nonsense is ignored: UTC
    expect(scores.standingOf('b').streak, 1);
  });
}
