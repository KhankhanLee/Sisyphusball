import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../copy.dart';

/// English or Korean. Starts in the device's language when it is Korean,
/// else English; a choice made in the game is remembered on the device.
class LanguageModel extends ChangeNotifier {
  LanguageModel({String Function()? deviceLanguage})
      : _device = deviceLanguage ?? (() => PlatformDispatcher.instance.locale.languageCode);

  final String Function() _device;
  static const _prefsKey = 'lang';

  Lang get lang => Copy.lang;

  Future<void> load() async {
    String? saved;
    try {
      saved = (await SharedPreferences.getInstance()).getString(_prefsKey);
    } catch (_) {}
    _set(Lang.values.where((l) => l.name == (saved ?? _device())).firstOrNull ?? Lang.en);
  }

  Future<void> toggle() async {
    _set(lang == Lang.en ? Lang.ko : Lang.en);
    try {
      await (await SharedPreferences.getInstance()).setString(_prefsKey, lang.name);
    } catch (_) {}
  }

  void _set(Lang l) {
    Copy.lang = l;
    notifyListeners();
  }
}
