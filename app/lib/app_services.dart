import 'package:sisyphus_core/sisyphus_core.dart' show CallbackObserver;

import 'ads/ad_breaks.dart';
import 'audio/sfx.dart';
import 'auth/auth_service.dart';
import 'auth/auth_strategy.dart';
import 'copy.dart';
import 'events.dart';
import 'data/api_client.dart';
import 'data/diagnostics.dart';
import 'data/live_feed.dart';
import 'data/models.dart';
import 'data/run_reporter.dart';
import 'game/game_controller.dart';
import 'game/sprites.dart';
import 'models/carvings_model.dart';
import 'models/language_model.dart';
import 'models/leaderboard_model.dart';
import 'models/look_model.dart';
import 'models/player_model.dart';
import 'models/presence_model.dart';
import 'models/scene_overlay_model.dart';
import 'models/screen_model.dart';
import 'models/tutorial_model.dart';
import 'payments/carve_service.dart';
import 'pi/pi_sdk.dart';
import 'shop/shop_service.dart';
import 'story/story_library.dart';

/// Composition root: creates every service and model once and wires the
/// observers to their subjects. This table is the whole event flow:
///
///   subject           →  observers
///   ──────────────       ───────────────────────────────────────────
///   GameController    →  RunReporter, ScreenModel, AdBreaks, Sfx
///   RunReporter       →  ScreenModel, PlayerModel, LeaderboardModel, PresenceModel, Sfx
///   AuthService       →  PlayerModel, Diagnostics (when given)
///   LiveFeed          →  LeaderboardModel, PresenceModel, CarvingsModel
///
/// Four subjects, eight observers, and most observers listen to more than
/// one subject: n:m.
class AppServices {
  AppServices({
    required Future<String?> Function() askGuestName,
    List<AuthStrategy>? authStrategies,
    ApiClient? api,
    Diagnostics? diagnostics,
    ShowAd? showAd,
    PayWithPi? pay,
    Sfx? sfx,
  })  : api = api ?? ApiClient(),
        sfx = sfx ?? Sfx() {
    game = GameController();
    this.sfx.music.will = () => game.lanes.isEmpty ? 1 : game.lanes.first.climber.will;
    tutorial = TutorialModel(game);
    feed = LiveFeed();
    auth = AuthService(this.api, authStrategies ?? [const PiAuthStrategy(), GuestAuthStrategy(askGuestName)]);
    reporter = RunReporter(this.api,
        currentHeight: () => game.height, currentX: () => game.lanes.first.climber.x, currentSeed: () => game.seed);
    overlay = SceneOverlayModel(
      player: player,
      leaderboard: leaderboard,
      presence: presence,
      carvings: carvings,
      looks: looks,
      sprites: sprites,
    );
    carve = CarveService(this.api, pay ?? piPay);
    shop = ShopService(this.api, pay ?? piPay, looks);
    ads = AdBreaks(showAd ?? piShowInterstitial, onResult: (r) => diagnostics?.report('ad', r));

    game
      ..attach(reporter)
      ..attach(screens)
      ..attach(ads)
      ..attach(this.sfx);
    reporter
      ..attach(screens)
      ..attach(player)
      ..attach(leaderboard)
      ..attach(presence)
      ..attach(this.sfx)
      ..attach(CallbackObserver<AppEvent>((e) {
        if (e is RunRecorded) refreshGhost().ignore(); // a new best may be the one to race now
      }));
    auth.attach(player);
    if (diagnostics != null) auth.attach(diagnostics);
    feed
      ..attach(leaderboard)
      ..attach(presence)
      ..attach(carvings);
  }

  final ApiClient api;

  // subjects
  late final GameController game;
  late final LiveFeed feed;
  late final AuthService auth;
  late final RunReporter reporter;

  late final AdBreaks ads;
  final Sfx sfx;
  late final CarveService carve;
  late final ShopService shop;

  // observers (UI state)
  late final screens = ScreenModel(
    runsSoFar: () => player.standing.runs,
    bestSoFar: () => player.standing.best,
    pastChapterOne: () => switch (story.byId('01-5-stays')) { final c? => story.isRead(c), null => false },
  );
  final player = PlayerModel();
  final leaderboard = LeaderboardModel();
  final presence = PresenceModel();
  final carvings = CarvingsModel();
  final looks = LookModel();
  final sprites = Sprites();
  final language = LanguageModel();
  late final story = StoryLibrary(language: () => language.lang.name);
  late final SceneOverlayModel overlay;
  late final TutorialModel tutorial;

  ServerSettings? _settings;

  /// Connects to the live feed, loads the server settings and signs in.
  Future<void> start() async {
    language.addListener(() => story.load()); // chapters in the new language
    await language.load();
    feed.connect();
    sprites.load().ignore();
    sfx.loadSettings().ignore();
    tutorial.load().ignore();
    final ServerSettings settings;
    try {
      settings = ServerSettings.fromJson(await api.get('/api/config'));
    } catch (e) {
      auth.fail('${Copy.signInFailed} $e');
      return;
    }
    _settings = settings;
    game
      ..seed = settings.seed
      ..mountainVersion = settings.mountainVersion;
    refreshGhost().ignore();
    carvings.setPrice(settings.carvePrice);
    player.enableNicknames(settings.nicknames);
    looks.setShopOpen(settings.shop);
    await auth.signIn(settings);
    if (player.signedIn) {
      await carve.settle(takePendingPayment());
      await shop.load();
    }
  }

  /// Fetches the week's best climb, to race as a ghost.
  Future<void> refreshGhost() async {
    try {
      final g = (await api.get('/api/ghost'))['ghost'];
      game.ghostRun = g is Map<String, dynamic> ? GhostRun.fromJson(g) : null;
    } catch (_) {
      // no ghost this time
    }
  }

  /// Moves to the new mountain if this week's has been replaced while the
  /// app stayed open. Call before starting a run.
  Future<void> ensureCurrentMountain({DateTime? now}) async {
    final settings = _settings;
    if (settings == null || !settings.isStale(now ?? DateTime.now())) return;
    try {
      final fresh = ServerSettings.fromJson(await api.get('/api/config'));
      _settings = fresh;
      game
        ..seed = fresh.seed
        ..mountainVersion = fresh.mountainVersion;
      await refreshGhost();
    } catch (_) {
      // offline: keep climbing last week's mountain
    }
  }

  void dispose() {
    feed.close();
    tutorial.dispose(); // before the game it listens to
    reporter.dispose();
    ads.dispose();
    auth.detachAll();
    game
      ..detachAll()
      ..dispose();
    for (final model in [screens, player, leaderboard, presence, carvings, looks, sprites, sfx, story, language]) {
      model.dispose();
    }
  }
}
