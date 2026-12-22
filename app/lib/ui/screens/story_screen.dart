import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'package:sisyphus_core/sisyphus_core.dart' show laneWidth;

import '../../copy.dart';
import '../../game/scenery.dart';
import '../../story/story_library.dart';
import '../../story/story_script.dart';
import '../story_motion.dart';
import '../theme.dart';

/// Plays one chapter: a background, a portrait on each side (the speaker
/// lit, the other dimmed), a name tag and a text box that types itself out.
/// Tap to finish the line, tap again for the next. Pictures that do not
/// exist yet are drawn as silhouettes.
///
/// The people breathe, react when they start a line and make the gestures
/// the chapter asks for (see story_motion.dart). People who walk on slide in
/// from their side. With reduced motion turned on, they only fade in and out.
class StoryScreen extends StatefulWidget {
  /// How tall each person stands next to Seorin and Sea (1). Portraits are
  /// cropped tight, so without this everyone would be drawn the same height.
  static const statures = {'gravel': 1.08, 'pip': 0.88};

  const StoryScreen({
    super.key,
    required this.chapter,
    required this.library,
    required this.onDone,
    this.fallbackPortraits = const {},
  });

  final Chapter chapter;
  final StoryLibrary library;

  /// Called at the end, or when skipped.
  final VoidCallback onDone;

  /// Asset paths to use for cast ids that have no story portrait (such as
  /// Seorin in the skin the player wears).
  final Map<String, String> fallbackPortraits;

  @override
  State<StoryScreen> createState() => _StoryScreenState();
}

class _StoryScreenState extends State<StoryScreen> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  double _clock = 0; // drives the scenery's drifting particles
  int _beat = -1; // index of the line on screen
  String? _bg, _left, _right, _panel;
  Beat? _line;
  int _shown = 0; // characters typed so far
  _Cue _leftCue = const _Cue(null, 0), _rightCue = const _Cue(null, 0);
  Timer? _typing;

  List<Beat> get _beats => widget.chapter.beats;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      if (_bg != null && _sceneHeights.containsKey(_bg)) setState(() => _clock = elapsed.inMicroseconds / 1e6);
    })
      ..start();
    _next();
  }

  bool _warmed = false;

  /// Decodes every portrait in the chapter up front, so someone stepping on
  /// is drawn at once rather than after a blank moment.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_warmed) return;
    _warmed = true;
    for (final beat in _beats) {
      if (beat case SetPortrait(castId: final id?)) {
        if (_portrait(id) case final asset?) precacheImage(AssetImage(asset), context, onError: (_, __) {});
      }
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _typing?.cancel();
    super.dispose();
  }

  String get _text => switch (_line) {
        Say(:final text) || Narrate(:final text) => text,
        _ => '',
      };

  /// Applies stage directions up to the next line and starts typing it.
  void _next() {
    _typing?.cancel();
    var i = _beat + 1;
    final gestures = <Gesture>[];
    for (; i < _beats.length; i++) {
      switch (_beats[i]) {
        case final Gesture g:
          gestures.add(g);
        case SetBackground(:final name):
          _bg = name;
        case SetPortrait(:final left, :final castId):
          left ? _left = castId : _right = castId;
        case ShowPanel(:final name):
          _panel = name;
        case Say() || Narrate():
          break;
      }
      if (_beats[i] is Say || _beats[i] is Narrate) break;
    }
    if (i >= _beats.length) {
      widget.onDone();
      return;
    }
    final speaker = switch (_beats[i]) { Say(:final castId) => castId, _ => null };
    // Each side gets a cue with every line: a gesture written for it, else
    // the speaker's own reaction, else nothing (which lets a slump go).
    _Cue cue(String side, String? who, _Cue last) {
      final asked = gestures
          .where((g) => g.who == side || (who != null && _person(g.who) == _person(who)))
          .map((g) => g.motion)
          .lastOrNull;
      final speaks = who != null && speaker != null && _person(who) == _person(speaker);
      return _Cue(asked ?? (speaks ? Motion.speak : null), last.serial + 1);
    }

    setState(() {
      _beat = i;
      _line = _beats[i];
      _shown = 0;
      _leftCue = cue('left', _left, _leftCue);
      _rightCue = cue('right', _right, _rightCue);
    });
    _typing = Timer.periodic(const Duration(milliseconds: 28), (t) {
      if (!mounted) return t.cancel();
      setState(() => _shown = (_shown + 1).clamp(0, _text.length));
      if (_shown >= _text.length) t.cancel();
    });
  }

  void _tap() {
    if (_shown < _text.length) {
      _typing?.cancel();
      setState(() => _shown = _text.length);
    } else {
      _next();
    }
  }

  /// `seorin-smile` is Seorin with another face: same person.
  static String _person(String id) => id.split('-').first;

  static double _stature(String? castId) => castId == null ? 1 : StoryScreen.statures[_person(castId)] ?? 1;

  String? _portrait(String? castId) {
    if (castId == null) return null;
    return widget.library.picture('portraits', castId) ??
        widget.library.picture('portraits', _person(castId)) ??
        widget.fallbackPortraits[_person(castId)];
  }

  bool _speaks(String? side, String? speaker) =>
      speaker == null || (side != null && _person(side) == _person(speaker));

  @override
  Widget build(BuildContext context) {
    final speaker = switch (_line) { Say(:final castId) => castId, _ => null };
    final name = switch (_line) { Say(:final speaker) => speaker, _ => null };
    final bg = _bg == null ? null : widget.library.picture('backgrounds', _bg!);
    final panel = _panel == null ? null : widget.library.picture('panels', _panel!);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _tap,
      child: ColoredBox(
        color: const Color(0xFF0B0A12),
        child: Stack(fit: StackFit.expand, children: [
          if (bg != null)
            Image.asset(bg, fit: BoxFit.cover)
          else if (_bg != null && _sceneHeights.containsKey(_bg))
            CustomPaint(painter: _Scenery(_sceneHeights[_bg]!, _clock)),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x33000000), Color(0x22000000), Color(0xCC000000)],
                stops: [0, 0.55, 1],
              ),
            ),
          ),
          if (_panel == null) ...[
            _Figure(
                left: true,
                castId: _left,
                asset: _portrait(_left),
                lit: _speaks(_left, speaker),
                stature: _stature(_left),
                cue: _leftCue),
            _Figure(
                left: false,
                castId: _right,
                asset: _portrait(_right),
                lit: _speaks(_right, speaker),
                stature: _stature(_right),
                cue: _rightCue),
          ] else
            _Panel(asset: panel, name: _panel!),
          Positioned(
            left: 12,
            right: 12,
            bottom: 18,
            child: SafeArea(top: false, child: _TextBox(name: name, text: _text, shown: _shown, done: _shown >= _text.length)),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Row(children: [
                const SizedBox(width: 16),
                Expanded(
                  child: Text(widget.chapter.title,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Palette.muted, fontSize: 13, fontWeight: FontWeight.w600)),
                ),
                TextButton(
                  onPressed: widget.onDone,
                  style: TextButton.styleFrom(foregroundColor: Palette.ink),
                  child: Text(Copy.skip),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Backgrounds without a picture: the mountain's own scenery at a height.
/// `landing` is the shelter on the mountainside, at dusk.
const _sceneHeights = {
  'landing': 30.0,
  'foothills': 8.0,
  'cliffs': 80.0,
  'clouds': 160.0,
  'starfield': 320.0,
  'nosummit': 560.0,
};

class _Scenery extends CustomPainter {
  _Scenery(this.height, this.time);

  final double height;
  final double time;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    final scale = (size.width < 480 ? size.width : 480) / laneWidth;
    paintBackdrop(canvas, area, cameraY: height, scale: scale, anchorY: size.height * 0.68, time: time);
    paintAtmosphere(canvas, area, cameraY: height, scale: scale, time: time);
  }

  @override
  bool shouldRepaint(_Scenery old) => old.height != height || old.time != time;
}

/// What a figure should do as a line appears; a new [serial] is a new cue.
class _Cue {
  const _Cue(this.motion, this.serial);
  final Motion? motion;
  final int serial;
}

class _Figure extends StatefulWidget {
  const _Figure({
    required this.left,
    required this.castId,
    required this.asset,
    required this.lit,
    required this.cue,
    this.stature = 1,
  });

  final double stature;
  final bool left;
  final String? castId;
  final String? asset;
  final bool lit;
  final _Cue cue;

  @override
  State<_Figure> createState() => _FigureState();
}

class _FigureState extends State<_Figure> with TickerProviderStateMixin {
  late final Ticker _ticker;
  final _time = ValueNotifier<double>(0);

  /// 1 while the person stands on stage; they leave by running it back to 0.
  late final AnimationController _presence = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    reverseDuration: const Duration(milliseconds: 180),
  )..addStatusListener(_leftStage);

  /// How far they have sunk (`@sink`).
  late final AnimationController _slump = AnimationController(vsync: this, duration: const Duration(milliseconds: 500));

  // Who is drawn: during a change of person, still the one walking off.
  String? _castId, _asset;
  double _stature = 1;

  Motion? _motion;
  double _motionAt = 0;
  int _serial = -1;

  @override
  void initState() {
    super.initState();
    _adopt();
    if (_castId != null) _presence.forward();
    _ticker = createTicker((elapsed) => _time.value = elapsed.inMicroseconds / 1e6)..start();
    _take(widget.cue);
  }

  @override
  void didUpdateWidget(_Figure old) {
    super.didUpdateWidget(old);
    final person = widget.castId?.split('-').first;
    if (person == _castId?.split('-').first) {
      _adopt(); // the same person, perhaps with another face
    } else if (_presence.isDismissed) {
      _enter();
    } else {
      _presence.reverse(); // [_leftStage] brings on whoever is next
    }
    _take(widget.cue);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _presence.dispose();
    _slump.dispose();
    _time.dispose();
    super.dispose();
  }

  void _adopt() {
    _castId = widget.castId;
    _asset = widget.asset;
    _stature = widget.stature;
  }

  void _enter() {
    setState(_adopt);
    if (_castId == null) return;
    _presence.forward(from: 0);
    // A gesture asked for while the last person was walking off is made by
    // this one, once they are on.
    if (_motion != null && _time.value - _motionAt < 0.5) _motionAt = _time.value + 0.12;
  }

  void _leftStage(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && mounted) _enter();
  }

  void _take(_Cue cue) {
    if (cue.serial == _serial) return;
    _serial = cue.serial;
    if (cue.motion == Motion.sink) {
      _slump.forward();
    } else {
      _slump.reverse();
      if (cue.motion != null) {
        _motion = cue.motion;
        _motionAt = _time.value;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final height = size.height * 0.62 * _stature;
    final person = _castId?.split('-').first;
    final bearing = Bearing.of(person ?? '');
    final phase = phaseOf(person ?? '');
    final facing = widget.left ? 1.0 : -1.0;
    final Widget body = _castId == null
        ? const SizedBox.shrink()
        : _asset != null
            ? Image.asset(_asset!, height: height, fit: BoxFit.contain, alignment: Alignment.bottomCenter)
            : _Silhouette(height: height, name: _castId!);
    return AnimatedPositioned(
      duration: const Duration(milliseconds: 250),
      bottom: size.height * 0.16,
      left: widget.left ? -size.width * 0.06 : null,
      right: widget.left ? null : -size.width * 0.06,
      width: size.width * 0.62 * _stature,
      height: height,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 250),
        opacity: widget.lit ? 1 : 0.4,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 250),
          scale: widget.lit ? 1 : 0.95,
          alignment: Alignment.bottomCenter,
          child: AnimatedBuilder(
            animation: Listenable.merge([_time, _presence, _slump]),
            child: body,
            builder: (context, child) {
              final on = Curves.easeOutCubic.transform(_presence.value);
              final pose = still
                  ? Pose.rest
                  : poseAt(bearing,
                      time: _time.value,
                      facing: facing,
                      phase: phase,
                      motion: _motion,
                      since: _time.value - _motionAt,
                      slump: Curves.easeInOut.transform(_slump.value));
              final offstage = still ? 0.0 : (1 - on) * size.width * 0.08 * -facing;
              return Opacity(
                opacity: on,
                child: Transform.translate(
                  offset: Offset(offstage + pose.dx * height, pose.dy * height),
                  child: Transform(
                    alignment: Alignment.bottomCenter,
                    transform: Matrix4.rotationZ(pose.angle)..scaleByDouble(pose.sx, pose.sy, 1, 1),
                    child: child,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Stands in for a portrait that has not been drawn yet.
class _Silhouette extends StatelessWidget {
  const _Silhouette({required this.height, required this.name});

  final double height;
  final String name;

  @override
  Widget build(BuildContext context) => Column(mainAxisAlignment: MainAxisAlignment.end, children: [
        Icon(Icons.person, size: height * 0.8, color: const Color(0xFF2A2436)),
        Text(name, style: const TextStyle(color: Color(0x66EFE6D8), fontSize: 12)),
      ]);
}

class _Panel extends StatelessWidget {
  const _Panel({required this.asset, required this.name});

  final String? asset;
  final String name;

  @override
  Widget build(BuildContext context) => Align(
        alignment: const Alignment(0, -0.35),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFF2B2340), width: 3),
              boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 30)],
            ),
            child: asset != null
                ? Image.asset(asset!, fit: BoxFit.contain)
                : AspectRatio(
                    aspectRatio: 4 / 5,
                    child: ColoredBox(
                      color: const Color(0xFF1A1524),
                      child: Center(child: Text(name, style: const TextStyle(color: Palette.muted))),
                    ),
                  ),
          ),
        ),
      );
}

class _TextBox extends StatelessWidget {
  const _TextBox({required this.name, required this.text, required this.shown, required this.done});

  final String? name;
  final String text;
  final int shown; // characters of [text] typed so far
  final bool done;

  /// The whole line is laid out from the start, the part not yet typed see
  /// through: words do not jump to the next line as they are typed, and
  /// Korean words stay whole ([Copy.keepWords]).
  TextSpan _span(TextStyle style) {
    final full = Copy.keepWords(text);
    var cut = 0;
    for (var typed = 0; cut < full.length && typed < shown; cut++) {
      if (full.codeUnitAt(cut) != 0x2060) typed++;
    }
    return TextSpan(style: style, children: [
      TextSpan(text: full.substring(0, cut)),
      TextSpan(text: full.substring(cut), style: const TextStyle(color: Color(0x00000000))),
    ]);
  }

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, children: [
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 120),
          padding: const EdgeInsets.fromLTRB(20, 26, 20, 22),
          decoration: BoxDecoration(
            color: const Color(0xEE100D18),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF3A3150)),
          ),
          child: Text.rich(_span(TextStyle(
              color: Palette.ink,
              fontSize: 16,
              height: 1.55,
              fontStyle: name == null ? FontStyle.italic : FontStyle.normal))),
        ),
        if (name != null)
          Positioned(
            left: 16,
            top: -14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF241D33),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Palette.accent.withValues(alpha: 0.7)),
              ),
              child: Text(name!, style: const TextStyle(color: Palette.ink, fontWeight: FontWeight.w800, fontSize: 14)),
            ),
          ),
        if (done)
          const Positioned(right: 16, bottom: 10, child: Icon(Icons.keyboard_double_arrow_right, color: Palette.accent, size: 20)),
      ]);
}
