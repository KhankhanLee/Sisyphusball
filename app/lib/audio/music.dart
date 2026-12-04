import 'dart:async';
import 'dart:math';

import 'tones.dart';

/// Music made as it plays: slow chords in D minor (Dm, B♭, F, C) under
/// sparse plucked notes that grow busier and change voice as the climb
/// reaches higher zones. When the will runs low the music muffles and a
/// heartbeat comes in. Between climbs it rests: chords only.
class Music {
  Music(this._tones, {Random? random, this.barSeconds = 2.4}) : _random = random ?? Random();

  final Tones _tones;
  final Random _random;
  final double barSeconds;

  /// The zone of the mountain being climbed (0..4), and whether a climb is
  /// on (between climbs only chords play).
  int zone = 0;
  bool climbing = false;

  /// The climber's will (0..1), read every bar.
  double Function()? will;

  Timer? _timer;
  int _bar = 0;

  bool get playing => _timer != null;

  static const _chords = [
    [146.83, 174.61, 220.00], // Dm
    [116.54, 146.83, 174.61], // B♭
    [174.61, 220.00, 261.63], // F
    [130.81, 164.81, 196.00], // C
  ];

  /// D minor pentatonic, two octaves: every note fits every chord.
  static const _notes = [293.66, 349.23, 392.00, 440.00, 523.25, 587.33, 698.46, 783.99, 880.00];

  // per zone: plucks per bar, their voice, octave, and how open the chords are
  static const _plucks = [1, 2, 2, 3, 1];
  static const _voices = ['triangle', 'triangle', 'sine', 'sine', 'sine'];
  static const _octave = [1.0, 1.0, 1.0, 2.0, 0.5];
  static const _openness = [800.0, 1000.0, 1400.0, 1600.0, 500.0];

  void start() {
    if (playing || !_tones.available) return;
    _bar = 0;
    _tones.setMusic(level: 0.6, seconds: 3);
    _timer = Timer.periodic(Duration(milliseconds: (barSeconds * 1000).round()), (_) => bar());
    bar();
  }

  void stop({double fade = 2}) {
    _timer?.cancel();
    _timer = null;
    _tones.setMusic(level: 0, seconds: fade);
  }

  /// Plays one bar (called by the timer; public for tests).
  void bar() {
    final w = climbing ? (will?.call() ?? 1) : 1.0;
    final low = w < 0.35;
    _tones.setMusic(level: 0.6, cutoff: low ? 350 + 2500 * w : 6000, seconds: 1.2);
    final z = zone.clamp(0, 4);
    if (_bar % 4 == 0) {
      final chord = _chords[(_bar ~/ 4) % _chords.length];
      _tones.pad([for (final f in chord) f * (z == 4 ? 0.5 : 1)],
          duration: barSeconds * 4 + 1.5, gain: 0.03, cutoff: _openness[z]);
    }
    if (climbing) {
      for (var i = 0; i < _plucks[z]; i++) {
        _tones.tone(
          freq: _notes[_random.nextInt(_notes.length)] * _octave[z],
          duration: 1.8,
          type: _voices[z],
          gain: 0.035,
          delay: (_random.nextInt(8) / 8) * barSeconds,
          music: true,
          reverb: 0.8,
        );
      }
      if (low) {
        // a heartbeat: lub-dub
        _tones.noise(duration: 0.16, from: 160, to: 45, gain: 0.3);
        _tones.noise(duration: 0.14, from: 140, to: 40, gain: 0.22, delay: 0.26);
      }
    }
    _bar++;
  }
}
