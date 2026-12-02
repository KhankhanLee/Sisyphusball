import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sisyphus_core/sisyphus_core.dart';

import '../events.dart';
import 'tones.dart';

/// Sound and vibration for the climb. An [Observer] of GameController (each
/// meter, crashes, the start) and RunReporter (a new best).
class Sfx extends ChangeNotifier implements Observer<AppEvent> {
  Sfx({Tones? tones, this.haptics = true}) : _tones = tones ?? Tones();

  final Tones _tones;
  final bool haptics;
  static const _prefsKey = 'muted';

  bool muted = false;

  /// C major pentatonic: each meter climbs one note, then wraps.
  static const _scale = [523.25, 587.33, 659.25, 783.99, 880.0, 1046.5];

  Future<void> loadSettings() async {
    try {
      muted = (await SharedPreferences.getInstance()).getBool(_prefsKey) ?? false;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> toggleMuted() async {
    muted = !muted;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setBool(_prefsKey, muted);
    } catch (_) {}
  }

  @override
  void onEvent(AppEvent event) {
    switch (event) {
      case RunStarted():
        _play(() {
          _tones.tone(freq: 392, duration: 0.12, type: 'triangle', gain: 0.06);
          _tones.tone(freq: 523.25, duration: 0.16, type: 'triangle', gain: 0.06, delay: 0.1);
        });
      case MeterGained(:final score):
        _play(() => _tones.tone(freq: _scale[score % _scale.length], duration: 0.07, type: 'triangle', gain: 0.05));
      case StoneCrashed(gaveUp: true):
        _play(() {
          _tones.tone(freq: 440, endFreq: 196, duration: 0.7, type: 'sine', gain: 0.07);
          _tones.tone(freq: 330, endFreq: 147, duration: 0.8, type: 'triangle', gain: 0.05, delay: 0.12);
        });
        _buzz(HapticFeedback.mediumImpact);
      case StoneCrashed():
        _play(() {
          _tones.tone(freq: 190, endFreq: 42, duration: 0.45, type: 'sawtooth', gain: 0.12);
          _tones.tone(freq: 95, endFreq: 30, duration: 0.6, type: 'triangle', gain: 0.18);
        });
        _buzz(HapticFeedback.heavyImpact);
      case RunRecorded(:final result) when result.isBest:
        _play(() {
          for (final (i, f) in [523.25, 659.25, 783.99, 1046.5].indexed) {
            _tones.tone(freq: f, duration: 0.18, type: 'triangle', gain: 0.06, delay: i * 0.09);
          }
        });
        _buzz(HapticFeedback.mediumImpact);
      default:
        break;
    }
  }

  void _buzz(Future<void> Function() impact) {
    if (!haptics || muted) return;
    try {
      impact().catchError((_) {});
    } catch (_) {}
  }

  void _play(void Function() sound) {
    if (!muted) sound();
  }
}
