import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models.dart';
import 'story_script.dart';

/// Every chapter in `assets/story/*.txt` (in file-name order), the pictures
/// they can use, and which chapters this device has read.
///
/// A chapter file may come in languages: `01-verdict.ko.txt` and
/// `01-verdict.en.txt` are the same chapter; the device's language is used
/// when present, else English, else whichever exists.
class StoryLibrary extends ChangeNotifier {
  StoryLibrary({AssetBundle? bundle, String Function()? language})
      : _bundle = bundle ?? rootBundle,
        _language = language ?? (() => PlatformDispatcher.instance.locale.languageCode);

  final AssetBundle _bundle;
  final String Function() _language;
  static const _prefsKey = 'story-read';

  List<Chapter> chapters = const [];
  Set<String> _pictures = const {};
  final _read = <String>{};

  Future<void> load() async {
    try {
      final assets = (await AssetManifest.loadFromAssetBundle(_bundle)).listAssets();
      _pictures = {for (final a in assets) if (a.startsWith('assets/story/') && !a.endsWith('.txt')) a};
      final byChapter = <String, Map<String, String>>{}; // id -> language -> path
      for (final a in assets) {
        final m = RegExp(r'^assets/story/([^/]+?)(?:\.([a-z]{2}))?\.txt$').firstMatch(a);
        if (m == null) continue;
        byChapter.putIfAbsent(m[1]!, () => {})[m[2] ?? ''] = a;
      }
      final lang = _language();
      final ids = byChapter.keys.toList()..sort();
      chapters = [
        for (final id in ids)
          Chapter.parse(id, await _bundle.loadString(_pick(byChapter[id]!, lang))),
      ];
      final saved = (await SharedPreferences.getInstance()).getStringList(_prefsKey) ?? const [];
      _read.addAll(saved);
    } catch (e) {
      debugPrint('story: $e');
    }
    notifyListeners();
  }

  static String _pick(Map<String, String> variants, String lang) =>
      variants[lang] ?? variants['en'] ?? variants[''] ?? variants.values.first;

  bool isOpen(Chapter c, Standing s) =>
      c.unlock.isOpen(runs: s.runs, best: s.best, feats: s.feats, total: s.totalMeters);

  bool isRead(Chapter c) => _read.contains(c.id);

  /// Open chapters not read yet, in order.
  List<Chapter> unread(Standing s) => [for (final c in chapters) if (isOpen(c, s) && !isRead(c)) c];

  /// Meters of total distance still to push before the next chapter that
  /// opens by distance; null when none is left to open that way.
  int? metersToNextChapter(Standing s) {
    int? left;
    for (final c in chapters) {
      if (c.unlock case TotalUnlock(:final meters) when s.totalMeters < meters) {
        final more = meters - s.totalMeters;
        if (left == null || more < left) left = more;
      }
    }
    return left;
  }

  Chapter? byId(String id) => chapters.where((c) => c.id == id).firstOrNull;

  Future<void> markRead(Chapter c) async {
    if (!_read.add(c.id)) return;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setStringList(_prefsKey, _read.toList());
    } catch (_) {}
  }

  /// The asset for picture [name] in [folder] (portraits, backgrounds or
  /// panels), whatever its format; null when there is none yet.
  String? picture(String folder, String name) {
    for (final ext in const ['webp', 'png', 'jpg', 'jpeg', 'gif']) {
      final path = 'assets/story/$folder/$name.$ext';
      if (_pictures.contains(path)) return path;
    }
    return null;
  }
}
