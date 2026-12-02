import 'game.dart';

/// The simulation always advances in steps of this many seconds, on the
/// player's device and when the server replays a climb.
const double frameTime = 1 / 60;

/// The longest climb a replay will run (one hour).
const int maxFrames = 60 * 60 * 60;

/// Everything the player did during one climb: whether they pushed and
/// where they steered, frame by frame. Stored as changes only: a flat list
/// of (frames since the previous change, pushing 0/1, steering step).
class InputLog {
  InputLog();

  final List<int> changes = [];
  int frames = 0;
  int _lastFrame = 0, _push = 0, _steer = Climber.steerSteps ~/ 2;

  /// Notes the input used for the next frame.
  void add({required bool pushing, required double targetX}) {
    final p = pushing ? 1 : 0, s = Climber.steerStep(targetX);
    if (p != _push || s != _steer) {
      changes.addAll([frames - _lastFrame, p, s]);
      _lastFrame = frames;
      _push = p;
      _steer = s;
    }
    frames++;
  }

  Map<String, dynamic> toJson() => {'frames': frames, 'inputs': changes};
}

/// Why a replay was refused.
class ReplayError implements Exception {
  ReplayError(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Plays a recorded climb again on [mountain] and returns the climber as it
/// ended. Throws [ReplayError] when the record is malformed.
Climber replay(Mountain mountain, {required Object? frames, required Object? inputs}) {
  if (frames is! int || frames < 0 || frames > maxFrames) throw ReplayError('bad frame count');
  if (inputs is! List || inputs.length % 3 != 0 || inputs.length > frames * 3) throw ReplayError('bad inputs');
  final c = Climber(mountain);
  var pushing = false;
  var i = 0, next = inputs.isEmpty ? -1 : _int(inputs[0]);
  for (var f = 0; f < frames; f++) {
    while (next == f) {
      final p = _int(inputs[i + 1]), s = _int(inputs[i + 2]);
      if (p != 0 && p != 1) throw ReplayError('bad inputs');
      pushing = p == 1;
      c.steerTo(s / Climber.steerSteps);
      i += 3;
      next = i < inputs.length ? f + _int(inputs[i]) : -1;
      if (next == f) throw ReplayError('bad inputs'); // two changes on one frame
    }
    c.step(frameTime, pushing: pushing);
  }
  if (i != inputs.length) throw ReplayError('inputs after the end');
  return c;
}

int _int(Object? v) => v is int && v >= 0 ? v : throw ReplayError('bad inputs');

/// Plays a recorded climb back one frame at a time, alongside a live one
/// (a ghost). The record is trusted: it was checked by the server.
class ReplayClimber {
  ReplayClimber(Mountain mountain, List<int> changes) : climber = Climber(mountain), _changes = changes {
    _next = changes.isEmpty ? -1 : changes[0];
  }

  final Climber climber;
  final List<int> _changes;
  int _i = 0, _next = -1, _frame = 0;
  bool _pushing = false;

  /// Advances one frame, as [InputLog] recorded it.
  void step() {
    while (_next == _frame && _i + 2 < _changes.length) {
      _pushing = _changes[_i + 1] == 1;
      climber.steerTo(_changes[_i + 2] / Climber.steerSteps);
      _i += 3;
      _next = _i < _changes.length ? _frame + _changes[_i] : -1;
    }
    climber.step(frameTime, pushing: _pushing);
    _frame++;
  }
}
