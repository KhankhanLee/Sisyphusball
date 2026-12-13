import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sisyphus_core/sisyphus_core.dart';
import 'package:sisyphusball/audio/music.dart';
import 'package:sisyphusball/audio/sfx.dart';
import 'package:sisyphusball/audio/tones.dart';
import 'package:sisyphusball/data/models.dart';
import 'package:sisyphusball/events.dart';
import 'package:sisyphusball/copy.dart';
import 'package:sisyphusball/game/game_controller.dart';
import 'package:sisyphusball/game/ghost_route.dart';
import 'package:sisyphusball/models/screen_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeTones implements Tones {
  final played = <double>[];
  final noises = <double>[], pads = <List<double>>[], levels = <(double, double)>[];

  @override
  bool get available => true;

  @override
  void unlock() {}

  @override
  void tone(
          {required double freq,
          double? endFreq,
          double duration = 0.1,
          String type = 'sine',
          double gain = 0.08,
          double delay = 0,
          double attack = 0.005,
          bool music = false,
          double reverb = 0}) =>
      played.add(freq);

  @override
  void noise(
          {double duration = 0.4,
          double from = 800,
          double to = 120,
          double gain = 0.15,
          double delay = 0,
          String filter = 'lowpass',
          double attack = 0.01,
          bool music = false}) =>
      noises.add(from);

  @override
  void pad(List<double> freqs, {double duration = 8, double gain = 0.05, double attack = 2, double cutoff = 900}) =>
      pads.add(freqs);

  @override
  void setMusic({required double level, double cutoff = 6000, double seconds = 1.5}) => levels.add((level, cutoff));
}

/// Pushes straight up until the stone hits a rock (or [limit] seconds pass).
List<AppEvent> climbUntilCrash(GameController game, {double limit = 120}) {
  final events = <AppEvent>[];
  game
    ..attach(CallbackObserver(events.add))
    ..start(GameMode.solo)
    ..setPushing(0, true);
  for (var t = 0.0; t < limit && events.whereType<StoneCrashed>().isEmpty; t += 1 / 60) {
    game.tick(1 / 60);
  }
  return events;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every meter climbed is announced once, with the new score', () {
    final events = climbUntilCrash(GameController(random: Random(1)));
    final meters = events.whereType<MeterGained>().map((e) => e.score).toList();
    final crash = events.whereType<StoneCrashed>().single;
    expect(meters, isNotEmpty);
    expect(meters.last, crash.score);
    expect(meters.toSet(), hasLength(meters.length));
  });

  test('a climb that ends on a rock says what it struck', () {
    final game = GameController(random: Random(1));
    final ended = <RunEnded>[];
    final events = climbUntilCrash(game..attach(CallbackObserver((e) {
      if (e is RunEnded) ended.add(e);
    })));
    expect(events.whereType<StoneCrashed>(), isNotEmpty);
    for (var i = 0; i < 300 && ended.isEmpty; i++) {
      game.tick(1 / 60);
    }
    expect(ended.single.causes.single, isIn(['rock', 'gate', 'rockfall']));
  });

  test('a crash shakes the lane and throws up dust that settles', () {
    final game = GameController(random: Random(1));
    climbUntilCrash(game);
    final lane = game.lanes.single;
    expect(lane.shake, greaterThan(0.9));
    expect(lane.dust, isNotEmpty);
    for (var i = 0; i < 60; i++) {
      game.tick(1 / 60);
    }
    expect(lane.shake, 0);
    expect(lane.dust, isEmpty);
    expect(lane.lean.abs(), greaterThan(0.2)); // staggering
  });

  test('Sfx plays a note per meter, a crash and a fanfare; silence when muted', () async {
    SharedPreferences.setMockInitialValues({});
    final tones = _FakeTones();
    final sfx = Sfx(tones: tones, haptics: false);

    sfx.onEvent(const MeterGained(0, 1));
    sfx.onEvent(const StoneCrashed(0, 1));
    sfx.onEvent(const RunRecorded(RunResult(score: 1, isBest: true)));
    sfx.onEvent(const RunRecorded(RunResult(score: 1)));
    expect(tones.played, hasLength(1 + 2 + 4));

    await sfx.toggleMuted();
    tones.played.clear();
    sfx.onEvent(const MeterGained(0, 2));
    sfx.onEvent(const StoneCrashed(0, 2));
    expect(tones.played, isEmpty);

    final again = Sfx(tones: tones, haptics: false);
    await again.loadSettings();
    expect(again.muted, isTrue);
  });

  test('the climb moves in whole frames and its record replays to the same score', () {
    final game = GameController(random: Random(2));
    final ended = <RunEnded>[];
    game
      ..attach(CallbackObserver((e) {
        if (e is RunEnded) ended.add(e);
      }))
      ..start(GameMode.solo)
      ..setPushing(0, true);
    final jitter = Random(5);
    var t = 0.0;
    while (ended.isEmpty && t < 300) {
      final dt = 0.008 + jitter.nextDouble() * 0.02; // uneven display frames
      if (jitter.nextDouble() < 0.02) game.steerBy(0, (jitter.nextDouble() - 0.5) * 0.3);
      if (jitter.nextDouble() < 0.01) game.setPushing(0, jitter.nextBool());
      game.tick(dt);
      t += dt;
    }
    final run = ended.single;
    final log = run.logs.single;
    final c = game.lanes.single.climber;
    expect(c.t, closeTo(log.frames * frameTime, 1e-6));
    final again = replay(Mountain(game.seed), frames: log.frames, inputs: log.changes);
    expect(again.score, run.scores.single);
    expect(again.state, ClimbState.over);
  });

  test('waiting until the will runs out ends the climb gently, with its own words', () {
    final game = GameController(random: Random(3));
    final events = <AppEvent>[];
    final screens = ScreenModel(random: Random(1));
    game
      ..attach(CallbackObserver(events.add))
      ..attach(screens)
      ..start(GameMode.solo)
      ..setPushing(0, true);
    for (var i = 0; i < 60; i++) {
      game.tick(1 / 60); // up a few meters, below the first rock
    }
    game.setPushing(0, false);
    for (var i = 0; i < 60 * 40 && events.whereType<RunEnded>().isEmpty; i++) {
      game.tick(1 / 60);
    }
    final crash = events.whereType<StoneCrashed>().single;
    expect(crash.gaveUp, isTrue);
    expect(events.whereType<RunEnded>().single.gaveUp, [true]);
    expect(Copy.gaveUpRefrains, contains(screens.refrain));
    expect(game.lanes.single.shake, lessThan(0.5), reason: 'a gentler fall than a crash');
  });

  test('Sfx sighs instead of crunching when the will runs out', () {
    final tones = _FakeTones();
    Sfx(tones: tones, haptics: false).onEvent(const StoneCrashed(0, 4, gaveUp: true));
    expect(tones.played, [440, 330]);
  });

  test('the week\'s best is raced as a ghost on the same mountain, frame for frame', () {
    // record a climb to race
    final first = GameController(random: Random(4));
    RunEnded? recorded;
    first
      ..attach(CallbackObserver((e) {
        if (e is RunEnded) recorded = e;
      }))
      ..start(GameMode.solo)
      ..setPushing(0, true);
    for (var i = 0; i < 60 * 120 && recorded == null; i++) {
      first.tick(1 / 60);
    }
    final log = recorded!.logs.single;
    final game = GameController(random: Random(5))
      ..ghostRun = GhostRun(
          username: 'atlas', score: recorded!.scores.single, seed: first.seed, frames: log.frames, inputs: log.changes);
    game.start(GameMode.solo);
    final lane = game.lanes.single;
    expect(lane.ghostName, 'atlas');
    game.setPushing(0, true);
    for (var i = 0; i < 30; i++) {
      game.tick(1 / 60);
    }
    // both pushed the same way so far: the ghost is right beside the stone
    expect(lane.ghost!.climber.y, closeTo(lane.climber.y, 1e-9));

    // another mountain: no ghost
    final other = GameController(seed: first.seed + 1)..ghostRun = game.ghostRun;
    other.start(GameMode.solo);
    expect(other.lanes.single.ghost, isNull);
  });

  test('the best climber\'s line is laid out ahead: where their stone was at each height', () {
    final first = GameController(random: Random(4));
    RunEnded? recorded;
    first
      ..attach(CallbackObserver((e) {
        if (e is RunEnded) recorded = e;
      }))
      ..start(GameMode.solo)
      ..setPushing(0, true);
    for (var i = 0; i < 60 * 120 && recorded == null; i++) {
      if (i % 90 == 0) first.steerBy(0, i % 180 == 0 ? 0.3 : -0.3); // weave, so the line bends
      first.tick(1 / 60);
    }
    final log = recorded!.logs.single;
    final game = GameController(random: Random(5))
      ..ghostRun = GhostRun(
          username: 'atlas', score: recorded!.scores.single, seed: first.seed, frames: log.frames, inputs: log.changes);
    game.start(GameMode.solo);
    final lane = game.lanes.single;
    final route = lane.ghostRoute!;
    expect(route.top, greaterThanOrEqualTo(recorded!.scores.single.toDouble()));
    expect(route.xAt(route.top + 1), isNull);
    expect(route.xs.toSet().length, greaterThan(2), reason: 'the line bends where they steered');

    // the line matches the ghost itself as it climbs past each mark
    var checked = 0;
    for (var i = 0; i < log.frames && lane.ghostFrames > 0; i++) {
      final g = lane.ghost!.climber, before = g.max;
      game.tick(1 / 60);
      final mark = (before / GhostRoute.step).floor() + 1;
      if (g.max >= mark * GhostRoute.step && g.state == ClimbState.climbing) {
        expect(route.xs[mark], g.x);
        checked++;
      }
    }
    expect(checked, greaterThan(10));

    // worked out once per ghost, not on every climb
    game.start(GameMode.solo);
    expect(game.lanes.single.ghostRoute, same(route));
  });

  test('on a 120 Hz screen the stone is drawn moving every refresh, not every other one', () {
    final game = GameController()
      ..start(GameMode.solo)
      ..setPushing(0, true);
    for (var i = 0; i < 30; i++) {
      game.tick(1 / 60); // get moving
    }
    final lane = game.lanes.single;
    final drawn = <double>[], simulated = <double>[];
    for (var i = 0; i < 12; i++) {
      game.tick(1 / 120);
      drawn.add(lane.viewY);
      simulated.add(lane.climber.y);
    }
    for (var i = 1; i < drawn.length; i++) {
      expect(drawn[i], greaterThan(drawn[i - 1]), reason: 'refresh $i');
    }
    expect({for (var i = 1; i < simulated.length; i++) simulated[i] == simulated[i - 1]}, contains(true),
        reason: 'the climb itself only moves every other refresh');
    for (var i = 0; i < drawn.length; i++) {
      expect(drawn[i], lessThanOrEqualTo(simulated[i]), reason: 'drawn between frames, never ahead');
    }
  });

  test('the music: chords every four bars, plucks while climbing, busier higher up, muffled when the will is low', () {
    final tones = _FakeTones();
    var will = 1.0;
    final music = Music(tones, random: Random(1))..will = () => will;
    for (var b = 0; b < 8; b++) {
      music.bar();
    }
    expect(tones.pads, hasLength(2), reason: 'a chord on bars 0 and 4');
    expect(tones.played, isEmpty, reason: 'between climbs: chords only');

    music
      ..climbing = true
      ..zone = 3;
    music.bar();
    expect(tones.played, hasLength(3), reason: 'the Starfield is busier');
    expect(tones.levels.last.$2, 6000);

    will = 0.1;
    tones.noises.clear();
    music.bar();
    expect(tones.levels.last.$2, lessThan(1000), reason: 'muffled');
    expect(tones.noises, hasLength(2), reason: 'a heartbeat');
  });

  test('Sfx starts the music with a climb, follows the zones, and the music can be turned off', () async {
    SharedPreferences.setMockInitialValues({});
    final tones = _FakeTones();
    final sfx = Sfx(tones: tones, haptics: false);
    await sfx.loadSettings();
    sfx.onEvent(const RunStarted(GameMode.solo));
    expect(sfx.music.playing, isTrue);
    sfx.onEvent(const ZoneReached(0, 2));
    expect(sfx.music.zone, 2);
    await sfx.toggleMusic();
    expect(sfx.music.playing, isFalse);
    expect(tones.levels.last.$1, 0);
    sfx.music.stop();
  });
}
