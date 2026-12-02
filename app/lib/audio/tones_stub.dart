/// Plays nothing outside the browser.
class Tones {
  void unlock() {}

  void tone({
    required double freq,
    double? endFreq,
    double duration = 0.1,
    String type = 'sine',
    double gain = 0.08,
    double delay = 0,
  }) {}
}
