import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sisyphus_core/sisyphus_core.dart';

import '../events.dart';
import 'music.dart';
import 'tones.dart';

/// Sound, music and vibration. An [Observer] of GameController (each
/// meter, zones, crashes, the start) and RunReporter (a new best).
class Sfx extends ChangeNotifier implements Observer<AppEvent> {
  Sfx({Tones? tones, this.haptics = true, Music? music}) : _tones = tones ?? Tones() {
    this.music = music ?? Music(_tones);
  }

  final Tones _tones;
  final bool haptics;
  late final Music music;
  static const _prefsKey = 'muted', _musicKey = 'music-off';

  /// The most recent Sfx: lets plain widgets (buttons) click.
  static Sfx? current;

  bool muted = false;
  bool musicOff = false;

  /// D minor pentatonic, in tune with the music: each meter climbs a note.
  static const _scale = [587.33, 698.46, 783.99, 880.0, 1046.5, 1174.66];

  Future<void> loadSettings() async {
    current = this;
    try {
      final prefs = await SharedPreferences.getInstance();
      muted = prefs.getBool(_prefsKey) ?? false;
      musicOff = prefs.getBool(_musicKey) ?? false;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> toggleMuted() async {
    muted = !muted;
    _musicFollows();
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setBool(_prefsKey, muted);
    } catch (_) {}
  }

  Future<void> toggleMusic() async {
    musicOff = !musicOff;
    _musicFollows();
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setBool(_musicKey, musicOff);
    } catch (_) {}
  }

  /// Starts the music once there is a gesture to allow it, unless off.
  void _musicFollows() {
    if (muted || musicOff) {
      music.stop(fade: 0.4);
    } else {
      music.start();
    }
  }

  @override
  void dispose() {
    music.stop(fade: 0);
    if (identical(current, this)) current = null;
    super.dispose();
  }

  /// A bright two-note call for a milestone (a new best, a new rank).
  void milestone() => _play(() {
        _tones.tone(freq: 880, duration: 0.5, type: 'triangle', gain: 0.05, reverb: 0.6);
        _tones.tone(freq: 1174.66, duration: 0.7, type: 'triangle', gain: 0.05, delay: 0.1, reverb: 0.6);
      });

  /// A soft tick for a button.
  void click() => _play(() => _tones.tone(freq: 1320, endFreq: 990, duration: 0.05, type: 'sine', gain: 0.025));

  @override
  void onEvent(AppEvent event) {
    switch (event) {
      case RunStarted():
        music
          ..zone = 0
          ..climbing = true;
        _musicFollows();
        _play(() {
          _tones.tone(freq: 293.66, duration: 0.5, type: 'triangle', gain: 0.06, reverb: 0.5);
          _tones.tone(freq: 440, duration: 0.6, type: 'triangle', gain: 0.05, delay: 0.12, reverb: 0.5);
        });
      case ZoneReached(:final zone):
        music.zone = zone;
        _play(() {
          // a rising arpeggio and a breath of wind
          for (final (i, f) in [293.66, 440.0, 587.33, 880.0].indexed) {
            _tones.tone(freq: f * (zone >= 3 ? 2 : 1), duration: 1.4, type: 'sine', gain: 0.05, delay: i * 0.12, reverb: 0.9);
          }
          _tones.noise(duration: 1.6, from: 400, to: 1800, gain: 0.05, filter: 'bandpass', attack: 0.6);
        });
      case RunEnded():
        music
          ..climbing = false
          ..zone = 0;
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
          _tones.noise(duration: 0.9, from: 900, to: 60, gain: 0.22); // the rumble of rock on rock
          _tones.tone(freq: 160, endFreq: 40, duration: 0.5, type: 'sawtooth', gain: 0.08);
          _tones.tone(freq: 80, endFreq: 30, duration: 0.7, type: 'triangle', gain: 0.18);
        });
        _buzz(HapticFeedback.heavyImpact);
      case RunRecorded(:final result) when result.isBest:
        _play(() {
          for (final (i, f) in [587.33, 698.46, 880.0, 1174.66].indexed) {
            _tones.tone(freq: f, duration: 0.5, type: 'triangle', gain: 0.06, delay: i * 0.09, reverb: 0.6);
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
