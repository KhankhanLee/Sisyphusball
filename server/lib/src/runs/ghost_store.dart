import 'dart:convert';
import 'dart:io';

/// A verified climb kept so others can race it: who, how high, on which
/// mountain, and the inputs that replay it.
class Ghost {
  const Ghost({
    required this.username,
    required this.score,
    required this.week,
    required this.seed,
    this.version = 1,
    required this.frames,
    required this.inputs,
  });

  factory Ghost.fromJson(Map<String, dynamic> j) => Ghost(
        username: j['username'] as String,
        score: j['score'] as int,
        week: j['week'] as int,
        seed: j['seed'] as int,
        version: j['version'] as int? ?? 1,
        frames: j['frames'] as int,
        inputs: (j['inputs'] as List).cast<int>(),
      );

  final String username;
  final int score;
  final int week;
  final int seed;
  final int version; // of the mountain
  final int frames;
  final List<int> inputs;

  Map<String, dynamic> toJson() =>
      {'username': username, 'score': score, 'week': week, 'seed': seed, 'version': version, 'frames': frames, 'inputs': inputs};
}

/// The best replayed climb of each week (this week's and last week's are
/// kept), optionally mirrored to a JSON file.
class GhostStore {
  GhostStore({this.path});

  final String? path;
  final Map<int, Ghost> _byWeek = {};

  Ghost? of(int week) => _byWeek[week];

  Future<void> load() async {
    final p = path;
    if (p == null || !await File(p).exists()) return;
    final data = jsonDecode(await File(p).readAsString()) as Map<String, dynamic>;
    for (final g in data['ghosts'] as List? ?? const []) {
      final ghost = Ghost.fromJson(g as Map<String, dynamic>);
      _byWeek[ghost.week] = ghost;
    }
  }

  /// Keeps [ghost] if it beats the best of its week. Returns whether it did.
  Future<bool> offer(Ghost ghost) async {
    final best = _byWeek[ghost.week];
    if (best != null && best.score >= ghost.score) return false;
    _byWeek[ghost.week] = ghost;
    _byWeek.removeWhere((week, _) => week < ghost.week - 1);
    final p = path;
    if (p != null) {
      final file = File(p);
      await file.parent.create(recursive: true);
      final tmp = File('$p.$pid.tmp');
      await tmp.writeAsString(jsonEncode({'ghosts': [for (final g in _byWeek.values) g.toJson()]}), flush: true);
      await tmp.rename(p);
    }
    return true;
  }
}
