import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sisyphus_core/sisyphus_core.dart';

import '../game/game_controller.dart';

/// A hint the first few times something comes up in a solo climb.
enum Hint {
  hold, // hold anywhere to push
  steer, // slide to steer
  gate, // steer through the opening
  will, // waiting costs will
  rockfall, // falling rock: wait for it or steer aside
  scree, // loose scree: the push is weak
}

/// First-run tips. Watches the game every frame and shows one [Hint] at a
/// time until the player has done what it says; each hint, once learned, is
/// remembered and never shown again.
class TutorialModel extends ChangeNotifier {
  TutorialModel(this.game) {
    game.addListener(_check);
  }

  final GameController game;
  static const _prefsKey = 'learned';

  final _learned = <Hint>{};
  int _willSeenAt = 0;
  bool _screeSeen = false;
  Hint? current;

  Future<void> load() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getStringList(_prefsKey) ?? const [];
      _learned.addAll(Hint.values.where((h) => saved.contains(h.name)));
    } catch (_) {}
    _check();
  }

  void _check() {
    final next = _hintNow();
    if (next != current) {
      current = next;
      notifyListeners();
    }
  }

  Hint? _hintNow() {
    if (game.mode != GameMode.solo) return null;
    final c = game.lanes.first.climber;
    if (c.state != ClimbState.climbing) return null;
    if (!_learned.contains(Hint.hold)) {
      if (c.score < 3) return Hint.hold;
      _learn(Hint.hold);
    }
    if (!_learned.contains(Hint.will) && c.will < 0.75) {
      if (current != Hint.will) _willSeenAt = c.score;
      if (c.score < _willSeenAt + 3) return Hint.will;
      _learn(Hint.will); // climbed on and watched it refill
    }
    if (!_learned.contains(Hint.steer)) {
      if ((c.x - 0.5).abs() < 0.15) return Hint.steer;
      _learn(Hint.steer);
    }
    final m = c.mountain;
    if (m.version >= 2 && !_learned.contains(Hint.scree) && m.pushAt(c.y) < 1) {
      _screeSeen = true;
      return Hint.scree;
    }
    if (_screeSeen && !_learned.contains(Hint.scree)) _learn(Hint.scree); // climbed out of it
    if (m.version >= 2 && !_learned.contains(Hint.rockfall)) {
      for (final o in m.inRange(c.y - 1, c.y + 8)) {
        if (o is! Rockfall) continue;
        if (c.y < o.y + Rockfall.span / 2) return Hint.rockfall;
        _learn(Hint.rockfall); // got past one
      }
    }
    if (!_learned.contains(Hint.gate)) {
      for (final o in c.mountain.inRange(c.y - 1, c.y + 7)) {
        if (o is! Gate) continue;
        if (c.y < o.y + 1) return Hint.gate;
        _learn(Hint.gate); // got through one
      }
    }
    return null;
  }

  void _learn(Hint hint) {
    _learned.add(hint);
    _save();
  }

  Future<void> _save() async {
    try {
      await (await SharedPreferences.getInstance()).setStringList(_prefsKey, [for (final h in _learned) h.name]);
    } catch (_) {}
  }

  @override
  void dispose() {
    game.removeListener(_check);
    super.dispose();
  }
}
