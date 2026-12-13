import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sisyphus_core/sisyphus_core.dart';
import 'package:sisyphusball/events.dart';
import 'package:sisyphusball/game/game_controller.dart';
import 'package:sisyphusball/game/spring.dart';

void main() {
  test('an underdamped spring overshoots its target, then settles on it', () {
    final spring = Spring(stiffness: 220, damping: 13)..target = 1;
    var peak = 0.0;
    for (var i = 0; i < 120; i++) {
      spring.step(1 / 60);
      peak = max(peak, spring.value);
    }
    expect(peak, greaterThan(1.05), reason: 'elastic: it goes past');
    expect(spring.value, closeTo(1, 0.01));
  });

  test('a push begins with a crouch that springs back up', () {
    final game = GameController(random: Random(1))..start(GameMode.solo);
    final lane = game.lanes.single;
    game.setPushing(0, true);
    var lowest = 0.0;
    for (var i = 0; i < 6; i++) {
      game.tick(1 / 60);
      lowest = min(lowest, lane.figureSquash.value);
    }
    expect(lowest, lessThan(-0.03), reason: 'anticipation');
    for (var i = 0; i < 60; i++) {
      game.tick(1 / 60);
    }
    expect(lane.figureSquash.value.abs(), lessThan(0.03), reason: 'back to a gentle rocking');
  });

  test('a crash holds still for a beat, squashes the stone and jolts the camera, then the stone falls', () {
    final game = GameController(random: Random(1));
    final events = <AppEvent>[];
    game
      ..attach(CallbackObserver(events.add))
      ..start(GameMode.solo)
      ..setPushing(0, true);
    final lane = game.lanes.single;
    while (events.whereType<StoneCrashed>().isEmpty) {
      game.tick(1 / 60);
    }
    expect(lane.hitStop, greaterThan(0));
    final struck = lane.climber.y, frames = lane.log.frames;
    game.tick(1 / 60);
    game.tick(1 / 60);
    expect(lane.climber.y, struck, reason: 'hit-stop: the climb waits');
    expect(lane.log.frames, frames, reason: 'and records nothing while it waits');
    var squashed = 0.0, jolted = 0.0;
    for (var i = 0; i < 12; i++) {
      game.tick(1 / 60);
      squashed = min(squashed, lane.stoneSquash.value);
      jolted = max(jolted, lane.cameraKick.value);
    }
    expect(lane.climber.y, lessThan(struck), reason: 'then it tumbles');
    expect(squashed, lessThan(-0.1));
    expect(jolted, greaterThan(0.2));
  });
}
