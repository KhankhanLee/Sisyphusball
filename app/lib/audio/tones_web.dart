import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('AudioContext')
extension type _AudioContext._(JSObject _) implements JSObject {
  external factory _AudioContext();
  external double get currentTime;
  external String get state;
  external JSObject get destination;
  external _Oscillator createOscillator();
  external _Gain createGain();
  external JSPromise<JSAny?> resume();
}

extension type _Param._(JSObject _) implements JSObject {
  external void setValueAtTime(double value, double time);
  external void exponentialRampToValueAtTime(double value, double time);
}

extension type _Oscillator._(JSObject _) implements JSObject {
  external set type(String value);
  external _Param get frequency;
  external void connect(JSObject node);
  external void start(double when);
  external void stop(double when);
}

extension type _Gain._(JSObject _) implements JSObject {
  external _Param get gain;
  external void connect(JSObject node);
}

/// Web Audio blips. Browsers only allow sound after a user gesture, so the
/// context is created (or resumed) by [unlock], called from the first touch.
class Tones {
  Tones() {
    // Any first touch or key press unlocks sound, whichever widget gets it.
    try {
      final doc = globalContext['document'] as JSObject;
      final unlockOnGesture = ((JSAny? _) => unlock()).toJS;
      for (final type in ['pointerdown', 'touchend', 'keydown']) {
        doc.callMethod('addEventListener'.toJS, type.toJS, unlockOnGesture);
      }
    } catch (_) {}
  }

  _AudioContext? _ctx;

  void unlock() {
    try {
      if (_ctx == null && globalContext.has('AudioContext')) _ctx = _AudioContext();
      if (_ctx?.state == 'suspended') _ctx!.resume();
    } catch (_) {
      _ctx = null; // no sound, no problem
    }
  }

  void tone({
    required double freq,
    double? endFreq,
    double duration = 0.1,
    String type = 'sine',
    double gain = 0.08,
    double delay = 0,
  }) {
    final ctx = _ctx;
    if (ctx == null || ctx.state != 'running') return;
    try {
      final t0 = ctx.currentTime + delay;
      final osc = ctx.createOscillator()..type = type;
      final amp = ctx.createGain();
      osc.frequency.setValueAtTime(freq, t0);
      if (endFreq != null) osc.frequency.exponentialRampToValueAtTime(endFreq, t0 + duration);
      amp.gain.setValueAtTime(gain, t0);
      amp.gain.exponentialRampToValueAtTime(0.0001, t0 + duration);
      osc.connect(amp);
      amp.connect(ctx.destination);
      osc.start(t0);
      osc.stop(t0 + duration + 0.02);
    } catch (_) {
      // a sound is never worth an error
    }
  }
}
