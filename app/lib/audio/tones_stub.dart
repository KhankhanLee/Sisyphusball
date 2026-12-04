/// Plays nothing outside the browser (tests, the VM).
class Tones {
  /// Whether sound can play here at all.
  bool get available => false;

  void unlock() {}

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
  }) {}

  void noise({
    double duration = 0.4,
    double from = 800,
    double to = 120,
    double gain = 0.15,
    double delay = 0,
    String filter = 'lowpass',
    double attack = 0.01,
    bool music = false,
  }) {}

  void pad(List<double> freqs, {double duration = 8, double gain = 0.05, double attack = 2, double cutoff = 900}) {}

  void setMusic({required double level, double cutoff = 6000, double seconds = 1.5}) {}
}
