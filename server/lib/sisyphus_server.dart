/// Scoreboard, ranking and live-feed server for Sisyphusball.
library;

import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf_static/shelf_static.dart';

import 'src/auth/auth_service.dart';
import 'src/auth/auth_strategy.dart';
import 'src/carvings/carving.dart' show defaultBlockedWords;
import 'src/carvings/carving_service.dart';
import 'src/carvings/carving_store.dart';
import 'src/config.dart';
import 'src/http/api_routes.dart';
import 'src/http/client_log.dart';
import 'src/http/middleware.dart';
import 'src/live/observers.dart';
import 'src/looks/look_service.dart';
import 'src/looks/look_store.dart';
import 'src/nicknames/nickname_service.dart';
import 'src/nicknames/nickname_store.dart';
import 'src/payments/payment_desk.dart';
import 'src/payments/pi_payments.dart';
import 'src/runs/ghost_store.dart';
import 'src/runs/mountain_calendar.dart';
import 'src/runs/run_registry.dart';
import 'src/scores/score_repository.dart';
import 'src/scores/score_service.dart';

export 'src/auth/auth_strategy.dart' show PiTokenVerifier;
export 'src/auth/identity.dart';
export 'src/carvings/carving.dart';
export 'src/carvings/carving_service.dart';
export 'src/carvings/carving_store.dart';
export 'src/looks/look_service.dart';
export 'src/looks/look_store.dart';
export 'src/nicknames/nickname_service.dart';
export 'src/nicknames/nickname_store.dart';
export 'src/payments/payment_desk.dart';
export 'src/payments/pi_payments.dart';
export 'src/config.dart';
export 'src/http/http_error.dart' show HttpError;
export 'src/events.dart';
export 'src/runs/ghost_store.dart';
export 'src/runs/mountain_calendar.dart';
export 'src/runs/presence.dart';
export 'src/runs/run_registry.dart' show FinishedRun, RunRegistry, maxReachableScore;
export 'src/scores/score_models.dart';
export 'src/scores/score_repository.dart';
export 'src/scores/score_service.dart';

/// Composition root: builds every service once and wires the observers.
///
///   subjects            observers
///   ─────────────       ──────────────────────────────
///   ScoreService   ──┬─▶ LiveClient (one per socket) ×N
///   RunRegistry    ──┤   ActivityLog (ScoreService only)
///   CarvingService ──┘
class SisyphusServer {
  SisyphusServer({
    required this.config,
    required ScoreRepository repository,
    PiTokenVerifier? verifyPiToken,
    CarvingStore? carvingStore,
    PiPayments? payments,
    NicknameStore? nicknameStore,
    LookStore? lookStore,
    GhostStore? ghostStore,
    MountainCalendar? calendar,
    IOSink? log,
  })  : _log = log,
        calendar = calendar ??
            MountainCalendar(
                baseSeed: config.seed,
                weekly: config.weeklyMountain,
                newestFromWeek: config.newestMountainFromWeek),
        ghosts = ghostStore ?? GhostStore(),
        runs = RunRegistry(verifyReplays: config.replayCheck) {
    scores = ScoreService(repository, boardSize: config.leaderboardSize, calendar: this.calendar);
    nicknames = NicknameService(
      nicknameStore ?? NicknameStore(),
      enabled: config.nicknames,
      nameTakenElsewhere: scores.usernameTakenElsewhere,
    );
    auth = AuthService(
      [
        verifyPiToken != null ? PiAuthStrategy(verifyPiToken) : PiAuthStrategy.platformApi(apiBase: config.piApiBase),
        if (config.allowGuests) GuestAuthStrategy(),
      ],
      personalize: nicknames.personalize,
    );
    carvings = CarvingService(
      carvingStore ?? CarvingStore(),
      price: config.carvePrice,
      bestOf: (uid) => scores.standingOf(uid).best,
      onCarved: (uid) => scores.award(uid, 'carver'),
      blocked: [...defaultBlockedWords, ...config.carvingBlocklist],
    );
    looks = LookService(lookStore ?? LookStore(), featsOf: scores.featsOf);
    payDesk = PaymentDesk(
      payments ??
          (config.piApiKey.isEmpty ? null : PiPaymentsApi(apiBase: config.piApiBase, apiKey: config.piApiKey)),
      [carvings, looks],
    );
    scores.attach(ActivityLog(log));
  }

  final ServerConfig config;
  final MountainCalendar calendar;
  final IOSink? _log;
  late final ScoreService scores;
  final RunRegistry runs;
  final GhostStore ghosts;
  late final AuthService auth;
  late final NicknameService nicknames;
  late final CarvingService carvings;
  late final LookService looks;
  late final PaymentDesk payDesk;

  Handler get handler {
    final api = ApiRoutes(
        config: config,
        auth: auth,
        scores: scores,
        runs: runs,
        calendar: calendar,
        ghosts: ghosts,
        carvings: carvings,
        looks: looks,
        payDesk: payDesk,
        nicknames: nicknames,
        clientLog: ClientLog(_log));
    var cascade = Cascade().add(api.router.call);
    final webDir = config.webDir;
    if (webDir != null && Directory(webDir).existsSync()) {
      cascade = cascade.add(const Pipeline()
          .addMiddleware(revalidateStaticFiles())
          .addHandler(createStaticHandler(webDir, defaultDocument: 'index.html')));
    }
    return const Pipeline()
        .addMiddleware(allowAnyOrigin())
        .addMiddleware(errorsAsJson())
        .addHandler(cascade.handler);
  }

  void close() {
    runs.dispose();
    scores.detachAll();
    carvings.detachAll();
  }
}

/// `dart:io` adds `X-Frame-Options: SAMEORIGIN` to every response. The Pi
/// Browser shows apps inside its own frame, so that header makes it refuse to
/// load the game (`net::ERR_BLOCKED_BY_RESPONSE`). Call this on the server
/// returned by `shelf_io.serve`.
void allowEmbeddingInPiBrowser(HttpServer server) =>
    server.defaultResponseHeaders.removeAll('x-frame-options');
