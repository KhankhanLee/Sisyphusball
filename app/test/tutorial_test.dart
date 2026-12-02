import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sisyphus_core/sisyphus_core.dart';
import 'package:sisyphusball/game/game_controller.dart';
import 'package:sisyphusball/models/tutorial_model.dart';

/// One gate at 20 m, nothing else.
class _GateAt20 extends Mountain {
  _GateAt20() {
    obstacles.add(const Gate(y: 20, gap: 0.4, phase: 1));
  }

  @override
  void ensure(double height) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('hints come one at a time until learned, and are never shown again', () async {
    SharedPreferences.setMockInitialValues({});
    final game = GameController();
    final tutorial = TutorialModel(game);
    await tutorial.load();
    expect(tutorial.current, isNull, reason: 'nothing on the title screen');

    game.start(GameMode.solo);
    game.mountain = _GateAt20();
    game.lanes = [Lane(game.mountain)];
    game.tick(0);
    expect(tutorial.current, Hint.hold);

    game.setPushing(0, true);
    final c = game.lanes.first.climber;
    while (c.score < 3) {
      game.tick(1 / 60);
    }
    expect(tutorial.current, Hint.steer);

    game.steerBy(0, 0.4);
    for (var i = 0; i < 30; i++) {
      game.tick(1 / 60);
    }
    expect(tutorial.current, isNull);

    while (c.y < 14) {
      game.tick(1 / 60);
    }
    expect(tutorial.current, Hint.gate);
    while (c.y < 22 && c.state == ClimbState.climbing) {
      game.tick(1 / 60);
    }
    expect(c.state, ClimbState.climbing, reason: 'steered into the opening (0.8)');
    expect(tutorial.current, isNull);
    tutorial.dispose();

    final again = TutorialModel(GameController()..start(GameMode.solo));
    await again.load();
    expect(again.current, isNull, reason: 'all learned, remembered');
  });

  test('the will hint comes as soon as waiting has cost something, before steering', () async {
    SharedPreferences.setMockInitialValues({'learned': ['hold']});
    final game = GameController();
    final tutorial = TutorialModel(game);
    await tutorial.load();
    game
      ..start(GameMode.solo)
      ..mountain = _GateAt20()
      ..lanes = [Lane(_GateAt20())]
      ..setPushing(0, true);
    final c = game.lanes.first.climber;
    while (c.score < 2) {
      game.tick(1 / 60);
    }
    expect(tutorial.current, Hint.steer);
    game.setPushing(0, false);
    while (c.will >= 0.75) {
      game.tick(1 / 60);
    }
    game.tick(1 / 60);
    expect(tutorial.current, Hint.will);
    tutorial.dispose();
  });
}
