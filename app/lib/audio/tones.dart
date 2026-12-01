/// Short synthesized sounds (no audio files). The web implementation uses
/// the Web Audio API; elsewhere every call is a no-op.
library;

export 'tones_stub.dart' if (dart.library.js_interop) 'tones_web.dart';
