/// A story chapter, written as plain text so it can be authored anywhere.
///
/// ```text
/// # title: The Verdict          chapter title (shown in the list)
/// # unlock: best 10             when it opens: start | runs N | best N | feat ID
/// @cast hermes Hermes           a portrait id and the name it speaks under
/// @bg night-mountain            background picture (assets/story/backgrounds)
/// @left sisyphe                 portrait on the left (assets/story/portraits)
/// @right hermes                 ... and on the right; `@right -` clears it
/// Hermes: Again?                a line spoken by a cast member (or anyone)
/// > The wind stops.             narration
/// @panel verdict-1              a full picture, like a comic panel (assets/story/panels); `@panel -` ends it
/// // a comment                  ignored, as are empty lines
/// ```
library;

import 'package:sisyphus_core/sisyphus_core.dart' show tierFor;

/// What opens a chapter.
sealed class Unlock {
  const Unlock();

  static Unlock parse(String text) {
    final parts = text.trim().split(RegExp(r'\s+'));
    final n = parts.length > 1 ? int.tryParse(parts[1]) : null;
    return switch (parts.first.toLowerCase()) {
      'runs' when n != null => RunsUnlock(n),
      'best' when n != null => BestUnlock(n),
      'feat' when parts.length > 1 => FeatUnlock(parts[1]),
      _ => const StartUnlock(),
    };
  }

  bool isOpen({required int runs, required int best, required Set<String> feats});

  /// What it takes, for a locked chapter.
  String get describe;
}

class StartUnlock extends Unlock {
  const StartUnlock();
  @override
  bool isOpen({required int runs, required int best, required Set<String> feats}) => true;
  @override
  String get describe => 'Open from the start';
}

class RunsUnlock extends Unlock {
  const RunsUnlock(this.runs);
  final int runs;
  @override
  bool isOpen({required int runs, required int best, required Set<String> feats}) => runs >= this.runs;
  @override
  String get describe => runs == 1 ? 'Finish a climb' : 'Finish $runs climbs';
}

class BestUnlock extends Unlock {
  const BestUnlock(this.meters);
  final int meters;
  @override
  bool isOpen({required int runs, required int best, required Set<String> feats}) => best >= meters;
  @override
  String get describe => 'Reach $meters m (${tierFor(meters).name})';
}

class FeatUnlock extends Unlock {
  const FeatUnlock(this.featId);
  final String featId;
  @override
  bool isOpen({required int runs, required int best, required Set<String> feats}) => feats.contains(featId);
  @override
  String get describe => 'Earn the feat "$featId"';
}

/// One step of a chapter.
sealed class Beat {
  const Beat();
}

/// Someone speaks. [castId] is set when the speaker is a cast member.
class Say extends Beat {
  const Say(this.speaker, this.text, this.castId);
  final String speaker;
  final String text;
  final String? castId;
}

class Narrate extends Beat {
  const Narrate(this.text);
  final String text;
}

/// Stage directions: they change the scene and take effect immediately.
class SetBackground extends Beat {
  const SetBackground(this.name);
  final String? name;
}

class SetPortrait extends Beat {
  const SetPortrait(this.left, this.castId);
  final bool left;
  final String? castId;
}

class ShowPanel extends Beat {
  const ShowPanel(this.name);
  final String? name;
}

class Chapter {
  const Chapter({required this.id, required this.title, required this.unlock, required this.beats, required this.cast});

  final String id;
  final String title;
  final Unlock unlock;
  final List<Beat> beats;

  /// Portrait id → display name.
  final Map<String, String> cast;

  /// Parses a chapter written in the format above. [id] usually comes from
  /// the file name.
  factory Chapter.parse(String id, String source) {
    var title = id;
    Unlock unlock = const StartUnlock();
    final cast = <String, String>{};
    final beats = <Beat>[];
    String? clear(String v) => v == '-' || v.isEmpty ? null : v;
    for (final raw in source.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty || line.startsWith('//')) continue;
      if (line.startsWith('#')) {
        final body = line.substring(1).trim();
        final colon = body.indexOf(':');
        if (colon < 0) continue;
        final key = body.substring(0, colon).trim().toLowerCase(), value = body.substring(colon + 1).trim();
        if (key == 'title') title = value;
        if (key == 'unlock') unlock = Unlock.parse(value);
        continue;
      }
      if (line.startsWith('@')) {
        final parts = line.substring(1).trim().split(RegExp(r'\s+'));
        final arg = parts.length > 1 ? parts[1] : '';
        switch (parts.first.toLowerCase()) {
          case 'cast' when parts.length > 2:
            cast[parts[1]] = parts.sublist(2).join(' ');
          case 'bg':
            beats.add(SetBackground(clear(arg)));
          case 'left':
            beats.add(SetPortrait(true, clear(arg)));
          case 'right':
            beats.add(SetPortrait(false, clear(arg)));
          case 'panel':
            beats.add(ShowPanel(clear(arg)));
        }
        continue;
      }
      if (line.startsWith('>')) {
        beats.add(Narrate(line.substring(1).trim()));
        continue;
      }
      final colon = line.indexOf(':');
      if (colon > 0 && colon < 30) {
        final speaker = line.substring(0, colon).trim();
        final castId = cast.entries
            .where((e) => e.value == speaker || e.key.toLowerCase() == speaker.toLowerCase())
            .map((e) => e.key)
            .firstOrNull;
        beats.add(Say(speaker, line.substring(colon + 1).trim(), castId ?? _bareId(speaker)));
      } else {
        beats.add(Narrate(line));
      }
    }
    return Chapter(id: id, title: title, unlock: unlock, beats: beats, cast: cast);
  }

  static String? _bareId(String speaker) => RegExp(r'^[a-z0-9_-]+$').hasMatch(speaker.toLowerCase())
      ? speaker.toLowerCase()
      : null;
}
