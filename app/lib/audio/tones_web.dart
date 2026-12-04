import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math';
import 'dart:typed_data';

/// A small synthesizer on the Web Audio API: sounds and music are made from
/// oscillators and noise, so there is nothing to download.
///
///   effects ─────────────────────────┐
///   music → low-pass → music level ──┼─→ master → speakers
///   (both can send) → reverb ────────┘
///
/// Browsers only allow sound after a user gesture, so everything is built
/// by [unlock], called from the first touch or key press.
class Tones {
  Tones() {
    try {
      final doc = globalContext['document'] as JSObject;
      final unlockOnGesture = ((JSAny? _) => unlock()).toJS;
      for (final type in ['pointerdown', 'touchend', 'keydown']) {
        doc.callMethod('addEventListener'.toJS, type.toJS, unlockOnGesture);
      }
    } catch (_) {}
  }

  /// Whether sound can play here at all (in a browser: yes, once allowed).
  bool get available => true;

  JSObject? _ctx;
  late JSObject _effects, _musicFilter, _musicLevel, _reverb, _noise;
  final _random = Random();

  bool get _running => _ctx != null && (_ctx!['state'] as JSString).toDart == 'running';
  double get _now => (_ctx!['currentTime'] as JSNumber).toDartDouble;
  JSObject _make(String what) => _ctx!.callMethod<JSObject>(what.toJS);
  JSObject _param(JSObject node, String name) => node[name] as JSObject;
  void _connect(JSObject from, JSObject to) => from.callMethod('connect'.toJS, to);
  void _set(JSObject param, double value, double at) =>
      param.callMethod('setValueAtTime'.toJS, value.toJS, at.toJS);
  void _ramp(JSObject param, double value, double at) =>
      param.callMethod('linearRampToValueAtTime'.toJS, value.toJS, at.toJS);
  void _expRamp(JSObject param, double value, double at) =>
      param.callMethod('exponentialRampToValueAtTime'.toJS, value.toJS, at.toJS);
  void _glide(JSObject param, double value, double seconds) =>
      param.callMethod('setTargetAtTime'.toJS, value.toJS, _now.toJS, (seconds / 3).toJS);

  void unlock() {
    try {
      if (_ctx == null && globalContext.has('AudioContext')) {
        final ctor = globalContext['AudioContext'] as JSFunction;
        _ctx = ctor.callAsConstructor<JSObject>();
        _build();
      }
      if (_ctx != null && !_running) _ctx!.callMethod('resume'.toJS);
    } catch (_) {
      _ctx = null; // no sound, no problem
    }
  }

  void _build() {
    final ctx = _ctx!;
    final master = _make('createGain');
    _set(_param(master, 'gain'), 0.9, 0);
    _connect(master, ctx['destination'] as JSObject);

    _effects = _make('createGain');
    _connect(_effects, master);

    _musicFilter = _make('createBiquadFilter')..['type'] = 'lowpass'.toJS;
    _set(_param(_musicFilter, 'frequency'), 6000, 0);
    _musicLevel = _make('createGain');
    _set(_param(_musicLevel, 'gain'), 0, 0);
    _connect(_musicFilter, _musicLevel);
    _connect(_musicLevel, master);

    // A hall: two seconds of fading noise as the impulse response.
    final rate = (ctx['sampleRate'] as JSNumber).toDartDouble;
    final length = (rate * 2.4).round();
    final impulse = ctx.callMethod<JSObject>('createBuffer'.toJS, 2.toJS, length.toJS, rate.toJS);
    for (var ch = 0; ch < 2; ch++) {
      final data = Float32List(length);
      for (var i = 0; i < length; i++) {
        data[i] = (_random.nextDouble() * 2 - 1) * pow(1 - i / length, 2.6).toDouble();
      }
      impulse.callMethod('copyToChannel'.toJS, data.toJS, ch.toJS);
    }
    final convolver = _make('createConvolver')..['buffer'] = impulse;
    _reverb = _make('createGain');
    _set(_param(_reverb, 'gain'), 0.5, 0);
    _connect(_reverb, convolver);
    _connect(convolver, master);

    // White noise to filter into rumbles, wind and thumps.
    final n = (rate * 2).round();
    _noise = ctx.callMethod<JSObject>('createBuffer'.toJS, 1.toJS, n.toJS, rate.toJS);
    final white = Float32List(n);
    for (var i = 0; i < n; i++) {
      white[i] = _random.nextDouble() * 2 - 1;
    }
    _noise.callMethod('copyToChannel'.toJS, white.toJS, 0.toJS);
  }

  /// A note: [freq] gliding to [endFreq], fading out over [duration].
  /// [music] routes it through the music level; [reverb] (0..1) sends some
  /// of it to the hall.
  void tone({
    required double freq,
    double? endFreq,
    double duration = 0.1,
    String type = 'sine',
    double gain = 0.08,
    double delay = 0,
    double attack = 0.005,
    bool music = false,
    double reverb = 0,
  }) {
    if (!_running) return;
    try {
      final t0 = _now + delay;
      final osc = _make('createOscillator')..['type'] = type.toJS;
      final amp = _make('createGain');
      _set(_param(osc, 'frequency'), freq, t0);
      if (endFreq != null) _expRamp(_param(osc, 'frequency'), endFreq, t0 + duration);
      final g = _param(amp, 'gain');
      _set(g, 0.0001, t0);
      _ramp(g, gain, t0 + attack);
      _expRamp(g, 0.0001, t0 + duration);
      _connect(osc, amp);
      _connect(amp, music ? _musicFilter : _effects);
      if (reverb > 0) _send(amp, reverb);
      osc.callMethod('start'.toJS, t0.toJS);
      osc.callMethod('stop'.toJS, (t0 + duration + 0.05).toJS);
    } catch (_) {}
  }

  /// Filtered noise: a rumble (low), wind (a band moving), a thump.
  void noise({
    double duration = 0.4,
    double from = 800,
    double to = 120,
    double gain = 0.15,
    double delay = 0,
    String filter = 'lowpass',
    double attack = 0.01,
    bool music = false,
  }) {
    if (!_running) return;
    try {
      final t0 = _now + delay;
      final src = _make('createBufferSource')..['buffer'] = _noise;
      final f = _make('createBiquadFilter')..['type'] = filter.toJS;
      _set(_param(f, 'frequency'), from, t0);
      _expRamp(_param(f, 'frequency'), to, t0 + duration);
      final amp = _make('createGain');
      final g = _param(amp, 'gain');
      _set(g, 0.0001, t0);
      _ramp(g, gain, t0 + attack);
      _expRamp(g, 0.0001, t0 + duration);
      _connect(src, f);
      _connect(f, amp);
      _connect(amp, music ? _musicFilter : _effects);
      src.callMethod('start'.toJS, t0.toJS);
      src.callMethod('stop'.toJS, (t0 + duration + 0.05).toJS);
    } catch (_) {}
  }

  /// A slow chord for the music: two detuned voices per note, softened and
  /// sent to the hall.
  void pad(List<double> freqs, {double duration = 8, double gain = 0.05, double attack = 2, double cutoff = 900}) {
    if (!_running) return;
    try {
      final t0 = _now;
      final soft = _make('createBiquadFilter')..['type'] = 'lowpass'.toJS;
      _set(_param(soft, 'frequency'), cutoff, t0);
      final amp = _make('createGain');
      final g = _param(amp, 'gain');
      _set(g, 0.0001, t0);
      _ramp(g, gain, t0 + attack);
      _ramp(g, gain * 0.8, t0 + duration - 1.5);
      _ramp(g, 0.0001, t0 + duration);
      _connect(soft, amp);
      _connect(amp, _musicFilter);
      _send(amp, 0.6);
      for (final f in freqs) {
        for (final detune in [-7.0, 7.0]) {
          final osc = _make('createOscillator')..['type'] = 'sawtooth'.toJS;
          _set(_param(osc, 'frequency'), f, t0);
          _set(_param(osc, 'detune'), detune, t0);
          _connect(osc, soft);
          osc.callMethod('start'.toJS, t0.toJS);
          osc.callMethod('stop'.toJS, (t0 + duration + 0.1).toJS);
        }
      }
    } catch (_) {}
  }

  /// How loud the music is and how open it sounds, gliding there over
  /// [seconds] (a low [cutoff] muffles it, as when the will runs low).
  void setMusic({required double level, double cutoff = 6000, double seconds = 1.5}) {
    if (_ctx == null) return;
    try {
      _glide(_param(_musicLevel, 'gain'), level, seconds);
      _glide(_param(_musicFilter, 'frequency'), cutoff, seconds);
    } catch (_) {}
  }

  void _send(JSObject node, double amount) {
    final s = _make('createGain');
    _set(_param(s, 'gain'), amount, 0);
    _connect(node, s);
    _connect(s, _reverb);
  }
}
