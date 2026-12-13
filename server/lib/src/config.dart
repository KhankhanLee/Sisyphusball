import 'package:sisyphus_core/sisyphus_core.dart';

class ServerConfig {
  const ServerConfig({
    this.port = 8080,
    this.sandbox = true,
    this.allowGuests = true,
    this.seed = defaultSeed,
    this.weeklyMountain = true,
    this.replayCheck = true,
    this.newestMountainFromWeek = 2972,
    this.validationKey = '',
    this.contactEmail = '',
    this.flutterEngine = '',
    this.debugShots = false,
    this.piApiKey = '',
    this.carvePrice = 1,
    this.carvingsFile,
    this.carvingBlocklist = const [],
    this.adminToken = '',
    this.nicknames = false,
    this.nicknamesFile,
    this.ghostsFile,
    this.looksFile,
    this.legalDir = 'legal',
    this.leaderboardSize = 50,
    this.piApiBase = 'https://api.minepi.com',
    this.dataFile,
    this.webDir,
  });

  /// Reads the environment. With `APP_ENV=production`, sandbox mode and guest
  /// play default to off so the ranking only holds verified Pioneers.
  factory ServerConfig.fromEnvironment(Map<String, String> env) {
    bool flag(String key, bool fallback) {
      final v = env[key];
      return v == null ? fallback : RegExp(r'^(1|true|yes)$', caseSensitive: false).hasMatch(v);
    }

    final production = env['APP_ENV'] == 'production';
    return ServerConfig(
      port: int.tryParse(env['PORT'] ?? '') ?? 8080,
      sandbox: flag('PI_SANDBOX', !production),
      allowGuests: flag('ALLOW_GUEST', !production),
      seed: int.tryParse(env['MOUNTAIN_SEED'] ?? '') ?? defaultSeed,
      weeklyMountain: flag('WEEKLY_MOUNTAIN', true),
      replayCheck: flag('REPLAY_CHECK', true),
      newestMountainFromWeek: int.tryParse(env['NEW_OBSTACLES_FROM_WEEK'] ?? '') ?? 2972,
      validationKey: env['PI_VALIDATION_KEY'] ?? '',
      contactEmail: env['CONTACT_EMAIL'] ?? '',
      flutterEngine: env['FLUTTER_ENGINE'] ?? '',
      debugShots: flag('DEBUG_SHOTS', false),
      piApiKey: env['PI_API_KEY'] ?? '',
      carvePrice: double.tryParse(env['CARVE_PRICE'] ?? '') ?? 1,
      carvingsFile: env['CARVINGS_FILE'] ?? _besideDataFile(env['DATA_FILE'] ?? 'data/scores.json', 'carvings.json'),
      carvingBlocklist: [
        for (final w in (env['CARVING_BLOCKLIST'] ?? '').split(','))
          if (w.trim().isNotEmpty) w.trim(),
      ],
      adminToken: env['ADMIN_TOKEN'] ?? '',
      nicknames: flag('NICKNAMES', false),
      nicknamesFile: env['NICKNAMES_FILE'] ?? _besideDataFile(env['DATA_FILE'] ?? 'data/scores.json', 'nicknames.json'),
      ghostsFile: env['GHOSTS_FILE'] ?? _besideDataFile(env['DATA_FILE'] ?? 'data/scores.json', 'ghosts.json'),
      looksFile: env['LOOKS_FILE'] ?? _besideDataFile(env['DATA_FILE'] ?? 'data/scores.json', 'looks.json'),
      legalDir: env['LEGAL_DIR'] ?? 'legal',
      piApiBase: env['PI_API_BASE'] ?? 'https://api.minepi.com',
      dataFile: env['DATA_FILE'] ?? 'data/scores.json',
      webDir: env['WEB_DIR'] ?? '../app/build/web',
    );
  }

  final int port;
  final bool sandbox;
  final bool allowGuests;
  /// The mountain; with [weeklyMountain], the base each week's is made from.
  final int seed;

  /// A new mountain (and a fresh weekly ranking) every Monday 00:00 UTC.
  final bool weeklyMountain;

  /// Every finished climb must come with its inputs, and the server replays
  /// them on the same mountain: the score has to be the one they earn.
  final bool replayCheck;

  /// The first week (see weekOf) whose mountain has rockfalls and scree;
  /// 0 turns them on at once (for a test server).
  final int newestMountainFromWeek;

  /// Served at /validation-key.txt for the Pi Developer Portal domain check.
  final String validationKey;

  /// Shown on the Privacy Policy and Terms pages.
  final String contactEmail;

  /// Flutter engine settings for browsers, as JSON, e.g.
  /// `{"renderer":"canvaskit","canvasKitForceCpuOnly":true}`. Served at
  /// /api/engine; lets the renderer be switched without a rebuild.
  final String flutterEngine;

  /// Lets the app upload a screenshot of its own rendering (debugging).
  final bool debugShots;

  /// The app's server API key from the Pi Developer Portal. Enables
  /// "Carve the Mountain" (Pi payments); empty turns it off.
  final String piApiKey;

  /// What one carving costs, in π.
  final double carvePrice;

  /// Where carvings are persisted; null keeps them in memory only.
  final String? carvingsFile;

  /// Words never carved, on top of the built-in list (CARVING_BLOCKLIST,
  /// comma-separated).
  final List<String> carvingBlocklist;

  /// Unlocks the operator's carving moderation (`X-Admin-Token` header).
  /// Empty turns those routes off.
  final String adminToken;

  /// Pi players choose a nickname that is shown instead of their Pi username.
  final bool nicknames;

  /// Where nicknames are persisted; null keeps them in memory only.
  final String? nicknamesFile;

  /// The best replayed climb of each week, raced as a ghost.
  final String? ghostsFile;

  /// Where characters, skins owned and worn are persisted; null keeps them
  /// in memory only.
  final String? looksFile;

  /// Where privacy.html and terms.html live.
  final String legalDir;
  final int leaderboardSize;
  final String piApiBase;

  /// Where the ranking is persisted; null keeps it in memory only.
  final String? dataFile;

  /// The Flutter web build (`app/build/web`) to serve, if any.
  final String? webDir;
}

String _besideDataFile(String dataFile, String name) {
  final slash = dataFile.lastIndexOf('/');
  return slash == -1 ? name : '${dataFile.substring(0, slash + 1)}$name';
}
