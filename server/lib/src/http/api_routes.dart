import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../auth/auth_service.dart';
import '../auth/identity.dart';
import '../carvings/carving_service.dart';
import '../config.dart';
import '../looks/look_service.dart';
import '../nicknames/nickname_service.dart';
import '../payments/payment_desk.dart';
import '../events.dart';
import '../live/observers.dart';
import '../runs/ghost_store.dart';
import '../runs/mountain_calendar.dart';
import '../runs/run_registry.dart';
import '../scores/score_service.dart';
import 'client_log.dart';
import 'debug_shots.dart';
import 'http_error.dart';
import 'legal_pages.dart';
import 'middleware.dart';

/// Thin HTTP controllers: parse the request, call a service, render JSON.
///
///   GET  /api/config               {sandbox, allowGuest, seed, week, weekEndsAt}
///   POST /api/auth                 {accessToken} | {guest, name}
///   GET  /api/me                   (bearer)
///   POST /api/me/nickname          (bearer) {nickname}         (NICKNAMES)
///   GET  /api/me/look              (bearer) → {look, owned}    characters & skins
///   POST /api/me/look              (bearer) {character, skin} → {look, owned}
///   POST /api/me/title             (bearer) {feat | null} → {standing}   title beside the name
///   GET  /api/leaderboard
///   GET  /api/ghost                {ghost: {username, score, seed, frames, inputs} | null}   this week's best, to race
///   POST /api/runs                 (bearer) {seed} → {runId, seed, week}
///   POST /api/runs/{id}/progress   (bearer) {height, x}
///   POST /api/runs/{id}/finish     (bearer) {score, frames, inputs, tz}   replayed (REPLAY_CHECK); tz in minutes
///   GET  /api/carvings             words carved into the mountain (not hidden)
///   POST /api/carvings/check       (bearer) {text, height}     may this be carved?
///   POST /api/carvings/report      (bearer, Pi) {ref}           3 reports hide it
///   GET  /api/admin/carvings       (X-Admin-Token) all, with reports
///   POST /api/admin/carvings/hide  (X-Admin-Token) {ref, hidden}
///   POST /api/payments/approve     (bearer) {paymentId}        carvings, skins
///   POST /api/payments/complete    (bearer) {paymentId, txid}
///   POST /api/payments/cancel      (bearer) {paymentId}        unfinished, no transaction
///   GET  /ws                       live feed: {"type":"board"|"live"|"carvings", ...}
///   POST /api/client-log           {event, detail, ua} from browsers, logged
///   GET  /api/engine               Flutter engine settings (FLUTTER_ENGINE)
///   POST /api/debug/shot, GET /api/debug/shot.png   app self-screenshot (DEBUG_SHOTS)
///   GET  /privacy, /terms          legal pages for the Pi Developer Portal
class ApiRoutes {
  ApiRoutes({
    required this.config,
    required this.auth,
    required this.scores,
    required this.runs,
    required this.calendar,
    required this.ghosts,
    required this.carvings,
    required this.looks,
    required this.payDesk,
    required this.nicknames,
    ClientLog? clientLog,
  })  : legal = LegalPages(directory: config.legalDir, contactEmail: config.contactEmail),
        clientLog = clientLog ?? ClientLog(),
        debugShots = DebugShots(enabled: config.debugShots);

  final ServerConfig config;
  final AuthService auth;
  final ScoreService scores;
  final RunRegistry runs;
  final MountainCalendar calendar;
  final GhostStore ghosts;
  final CarvingService carvings;
  final LookService looks;
  final PaymentDesk payDesk;
  final NicknameService nicknames;
  final LegalPages legal;
  final ClientLog clientLog;
  final DebugShots debugShots;

  Router get router => Router()
    ..get('/api/config', _config)
    ..post('/api/auth', _signIn)
    ..get('/api/me', _me)
    ..post('/api/me/nickname', _setNickname)
    ..get('/api/me/look', _look)
    ..post('/api/me/look', _equip)
    ..post('/api/me/title', _chooseTitle)
    ..get('/api/leaderboard', _leaderboard)
    ..get('/api/ghost', _ghost)
    ..post('/api/runs', _startRun)
    ..post('/api/runs/<id>/progress', _progress)
    ..post('/api/runs/<id>/finish', _finish)
    ..get('/api/carvings', _carvings)
    ..post('/api/carvings/check', _checkCarving)
    ..post('/api/carvings/report', _reportCarving)
    ..get('/api/admin/carvings', _adminCarvings)
    ..post('/api/admin/carvings/hide', _adminHideCarving)
    ..post('/api/payments/approve', _approvePayment)
    ..post('/api/payments/complete', _completePayment)
    ..post('/api/payments/cancel', _cancelPayment)
    ..post('/api/client-log', clientLog.handle)
    ..get('/api/engine', _engine)
    ..post('/api/debug/shot', debugShots.upload)
    ..get('/api/debug/shot.png', debugShots.latest)
    ..get('/ws', webSocketHandler(_onSocket))
    ..get('/validation-key.txt', _validationKey)
    ..get('/privacy', (Request _) => legal.render('privacy'))
    ..get('/terms', (Request _) => legal.render('terms'))
    ..all('/api/<rest|.*>', (Request _) => throw HttpError(404, 'not found'));

  Response _config(Request _) =>
      jsonResponse({
        'sandbox': config.sandbox,
        'allowGuest': config.allowGuests,
        'seed': calendar.seed,
        'mountainVersion': calendar.versionOf(calendar.week),
        'week': calendar.week,
        if (calendar.endsAt case final ends?) 'weekEndsAt': ends.millisecondsSinceEpoch,
        if (config.debugShots) 'debugShots': true,
        if (payDesk.enabled) 'carvePrice': config.carvePrice,
        if (payDesk.enabled) 'shop': true,
        if (nicknames.enabled) 'nicknames': true,
      });

  Future<Response> _signIn(Request req) async {
    final (token, who) = await auth.signIn(await readJson(req));
    return jsonResponse({'token': token, ..._userAndStanding(who)});
  }

  Response _me(Request req) => jsonResponse(_userAndStanding(auth.requireSession(req.headers['authorization'])));

  Future<Response> _setNickname(Request req) async {
    final who = auth.requireSession(req.headers['authorization']);
    final name = await nicknames.set(who, (await readJson(req))['nickname']);
    auth.rename(who.uid, name);
    scores.rename(who.uid, name);
    return jsonResponse(_userAndStanding(auth.requireSession(req.headers['authorization'])));
  }

  Future<Response> _chooseTitle(Request req) async {
    final who = auth.requireSession(req.headers['authorization']);
    final standing = scores.chooseTitle(who.uid, (await readJson(req))['feat']);
    return jsonResponse({'standing': standing.toJson()});
  }

  Response _look(Request req) => jsonResponse(looks.stateOf(auth.requireSession(req.headers['authorization']).uid));

  Future<Response> _equip(Request req) async {
    final who = auth.requireSession(req.headers['authorization']);
    final body = await readJson(req);
    return jsonResponse(await looks.equip(who, body['character'], body['skin']));
  }

  Map<String, dynamic> _userAndStanding(Identity who) => {
        'user': {...who.toJson(), if (nicknames.needsNickname(who)) 'needsNickname': true},
        'standing': scores.standingOf(who.uid).toJson(),
      };

  /// Only the Flutter loader settings we know about pass through.
  Response _engine(Request _) {
    const allowed = {'renderer', 'canvasKitVariant', 'canvasKitForceCpuOnly'};
    Map<String, dynamic> settings = {};
    try {
      final parsed = config.flutterEngine.isEmpty ? null : jsonDecode(config.flutterEngine);
      if (parsed is Map<String, dynamic>) {
        settings = {for (final e in parsed.entries) if (allowed.contains(e.key)) e.key: e.value};
      }
    } on FormatException {
      // a malformed value means defaults
    }
    return jsonResponse(settings);
  }

  Response _ghost(Request _) => jsonResponse({'ghost': ghosts.of(calendar.week)?.toJson()});

  Response _leaderboard(Request _) => jsonResponse(scores.leaderboard().toJson());

  /// The client says which mountain it is on; a run counts for that week,
  /// as long as it is this week's or last week's mountain.
  Future<Response> _startRun(Request req) async {
    final who = auth.requireSession(req.headers['authorization']);
    final week = calendar.weekOfSeed((await readJson(req))['seed']);
    if (week == null) throw HttpError(409, 'this mountain is gone; reload for this week\'s');
    final seed = calendar.seedOf(week), version = calendar.versionOf(week);
    return jsonResponse({
      'runId': runs.start(who, week: week, seed: seed, version: version),
      'seed': seed,
      'week': week,
      'mountainVersion': version,
    });
  }

  Future<Response> _progress(Request req, String id) async {
    final who = auth.requireSession(req.headers['authorization']);
    final body = await readJson(req);
    final height = body['height'];
    if (height is num) runs.progress(id, who, height, body['x']);
    return jsonResponse({'ok': true});
  }

  Future<Response> _finish(Request req, String id) async {
    final who = auth.requireSession(req.headers['authorization']);
    final body = await readJson(req, maxBytes: 2 * 1024 * 1024); // an hour's inputs at most
    final run = runs.finish(id, who, body['score'], frames: body['frames'], inputs: body['inputs']);
    final result =
        scores.record(who, run.score,
            week: run.week, walls: run.walls, gaveUp: run.gaveUp, seconds: run.seconds, tz: body['tz']);
    if (run.gaveUp != null && run.score > 0) {
      // replayed and verified: the week's best becomes the ghost to race
      await ghosts.offer(Ghost(
        username: who.username,
        score: run.score,
        week: run.week,
        seed: run.seed,
        version: run.version,
        frames: body['frames'] as int,
        inputs: (body['inputs'] as List).cast<int>(),
      ));
    }
    return jsonResponse({
      'score': run.score,
      'newFeats': result.newFeats,
      'isBest': result.isBest,
      'standing': result.standing.toJson(),
      'stats': scores.leaderboard().totals.toJson(),
    });
  }

  Response _carvings(Request _) => jsonResponse({'carvings': [for (final c in carvings.carvings) c.toPublicJson()]});

  /// Asked before the wallet opens, so a carving that would be refused
  /// never costs the player a trip through it.
  Future<Response> _checkCarving(Request req) async {
    final who = auth.requireSession(req.headers['authorization']);
    carvings.check(who, await readJson(req));
    return jsonResponse({'ok': true});
  }

  Future<Response> _reportCarving(Request req) async {
    final who = auth.requireSession(req.headers['authorization']);
    await carvings.report(who, (await readJson(req))['ref']);
    return jsonResponse({'ok': true});
  }

  /// Operator only: every carving with its reports, hidden ones included.
  Response _adminCarvings(Request req) {
    _requireAdmin(req);
    return jsonResponse({'carvings': [for (final c in carvings.everything.reversed) c.toAdminJson()]});
  }

  /// Operator only: {ref, hidden} hides a carving (true) or restores it.
  Future<Response> _adminHideCarving(Request req) async {
    _requireAdmin(req);
    final body = await readJson(req);
    await carvings.setHidden(body['ref'], hidden: body['hidden'] != false);
    return jsonResponse({'ok': true});
  }

  /// The operator's token, compared in constant time. Without one set, the
  /// admin routes do not exist.
  void _requireAdmin(Request req) {
    final want = config.adminToken, got = req.headers['x-admin-token'] ?? '';
    if (want.isEmpty) throw HttpError(404, 'not found');
    var diff = want.length ^ got.length;
    for (var i = 0; i < want.length; i++) {
      diff |= want.codeUnitAt(i) ^ (i < got.length ? got.codeUnitAt(i) : 0);
    }
    if (diff != 0) throw HttpError(403, 'forbidden');
  }

  Future<Response> _approvePayment(Request req) async {
    final who = auth.requireSession(req.headers['authorization']);
    final id = (await readJson(req))['paymentId'];
    if (id is! String || id.isEmpty) throw HttpError(400, 'paymentId required');
    await payDesk.approve(who, id);
    return jsonResponse({'ok': true});
  }

  Future<Response> _completePayment(Request req) async {
    final who = auth.requireSession(req.headers['authorization']);
    final body = await readJson(req);
    final id = body['paymentId'], txid = body['txid'];
    if (id is! String || id.isEmpty || txid is! String || txid.isEmpty) throw HttpError(400, 'paymentId and txid required');
    return jsonResponse(await payDesk.complete(who, id, txid));
  }

  Future<Response> _cancelPayment(Request req) async {
    final who = auth.requireSession(req.headers['authorization']);
    final id = (await readJson(req))['paymentId'];
    if (id is! String || id.isEmpty) throw HttpError(400, 'paymentId required');
    await payDesk.cancel(who, id);
    return jsonResponse({'ok': true});
  }

  Response _validationKey(Request _) {
    if (config.validationKey.isEmpty) throw HttpError(404, 'not found');
    return Response.ok(config.validationKey, headers: {'Content-Type': 'text/plain'});
  }

  /// Each socket becomes one more observer of both subjects.
  void _onSocket(WebSocketChannel socket, String? _) {
    LiveClient.connect(
      socket,
      subjects: [scores, runs, carvings],
      initial: [
        LeaderboardChanged(scores.leaderboard()),
        PresenceChanged(runs.presence()),
        CarvingsChanged(carvings.carvings),
      ],
    );
  }
}
