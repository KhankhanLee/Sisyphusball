import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shelf/shelf_io.dart' as io;
import 'package:sisyphus_core/sisyphus_core.dart';
import 'package:sisyphus_server/sisyphus_server.dart';
import 'package:test/test.dart';

/// Pushes straight up until the stone hits something, then lets it fall to
/// the bottom: a real, short climb on [seed]'s mountain, recorded.
(int, InputLog) straightUp(int seed, [int version = 1]) {
  final c = Climber(Mountain(seed, version));
  final log = InputLog();
  while (c.state != ClimbState.over && log.frames < 60 * 120) {
    final pushing = c.state == ClimbState.climbing;
    log.add(pushing: pushing, targetX: c.targetX);
    c.step(frameTime, pushing: pushing);
  }
  return (c.score, log);
}

void main() {
  late HttpServer server;
  late SisyphusServer app;
  late Uri base;

  setUp(() async {
    app = SisyphusServer(
      config: const ServerConfig(allowGuests: true),
      repository: InMemoryScoreRepository(),
      verifyPiToken: (_) async => throw StateError('no Pi here'),
      log: IOSink(StreamController<List<int>>().sink),
    );
    server = await io.serve(app.handler, InternetAddress.loopbackIPv4, 0);
    base = Uri.parse('http://127.0.0.1:${server.port}');
  });

  tearDown(() async {
    app.close();
    await server.close(force: true);
  });

  Future<(int, Map<String, dynamic>)> call(String path, {Object? body, String? token}) async {
    final req = http.Request('POST', base.resolve(path))..headers['Content-Type'] = 'application/json';
    if (token != null) req.headers['Authorization'] = 'Bearer $token';
    if (body != null) req.body = jsonEncode(body);
    final res = await http.Response.fromStream(await req.send());
    return (res.statusCode, jsonDecode(res.body) as Map<String, dynamic>);
  }

  /// Signs in a guest, starts a run on this week's mountain and returns
  /// (token, runId), after waiting long enough for [score] to be plausible.
  Future<(String, String)> startRun(int score) async {
    final (_, auth) = await call('/api/auth', body: {'guest': true, 'name': 'Climber'});
    final token = auth['token'] as String;
    final (_, run) = await call('/api/runs', token: token, body: {'seed': app.calendar.seed});
    final wait = ((score - 3) / (maxPointsPerSecond * 1.15) * 1000).ceil() + 50;
    await Future<void>.delayed(Duration(milliseconds: wait.clamp(0, 30000)));
    return (token, run['runId'] as String);
  }

  test('a climb whose inputs earn its score is recorded', () async {
    final (score, log) = straightUp(app.calendar.seed);
    expect(score, greaterThan(3));
    final (token, id) = await startRun(score);
    final (status, body) = await call('/api/runs/$id/finish', token: token, body: {'score': score, ...log.toJson()});
    expect(status, 200, reason: '$body');
    expect(body['standing']['best'], score);
    final board = await http.get(base.resolve('/api/leaderboard'));
    final endings = (jsonDecode(board.body) as Map)['stats']['endings'];
    expect(endings['rock'], 1, reason: 'the replay showed it hit something');
    expect(endings['will'], 0);

    // the week's best replayed climb becomes the ghost others race
    final ghost = (jsonDecode((await http.get(base.resolve('/api/ghost'))).body) as Map)['ghost'] as Map;
    expect(ghost['score'], score);
    expect(ghost['seed'], app.calendar.seed);
    expect(ghost['frames'], log.frames);
    expect(ReplayClimberCheck.finalScore(ghost), score);
  });

  test('a score the inputs do not earn is refused', () async {
    final (score, log) = straightUp(app.calendar.seed);
    final (token, id) = await startRun(score + 1);
    final (status, body) =
        await call('/api/runs/$id/finish', token: token, body: {'score': score + 1, ...log.toJson()});
    expect(status, 422);
    expect(body['error'], contains('does not add up'));
  });

  test('a climb that has not ended, a record from another mountain, or none at all is refused', () async {
    final (score, log) = straightUp(app.calendar.seed);
    final cut = {'frames': log.frames ~/ 2, 'inputs': const <int>[]}; // stopped half way
    var (token, id) = await startRun(score);
    expect((await call('/api/runs/$id/finish', token: token, body: {'score': score, ...cut})).$1, 422);

    final (otherScore, otherLog) = straightUp(app.calendar.seed + 1);
    (token, id) = await startRun(otherScore);
    final other = await call('/api/runs/$id/finish', token: token, body: {'score': otherScore, ...otherLog.toJson()});
    if (otherScore != score) expect(other.$1, 422);

    (token, id) = await startRun(0);
    final (old, body) = await call('/api/runs/$id/finish', token: token, body: {'score': 0});
    expect(old, 400);
    expect(body['error'], contains('reload'));
  });

  test('a climb that would take longer than the run is refused', () async {
    final log = InputLog();
    for (var f = 0; f < 60 * 60; f++) {
      log.add(pushing: false, targetX: 0.5);
    }
    final (token, id) = await startRun(0);
    final (status, body) = await call('/api/runs/$id/finish', token: token, body: {'score': 0, ...log.toJson()});
    expect(status, 422);
    expect(body['error'], contains('longer'));
  });

  test('a climb on the newest mountain is replayed on that mountain', () async {
    app.close();
    await server.close(force: true);
    app = SisyphusServer(
      config: const ServerConfig(allowGuests: true, newestMountainFromWeek: 0),
      repository: InMemoryScoreRepository(),
      verifyPiToken: (_) async => throw StateError('no Pi here'),
      log: IOSink(StreamController<List<int>>().sink),
    );
    server = await io.serve(app.handler, InternetAddress.loopbackIPv4, 0);
    base = Uri.parse('http://127.0.0.1:${server.port}');
    final (_, config) = await call('/api/auth', body: {'guest': true, 'name': 'Climber'});
    expect(config['token'], isNotNull);
    final (score, log) = straightUp(app.calendar.seed, latestMountainVersion);
    final (token, id) = await startRun(score);
    final (status, body) = await call('/api/runs/$id/finish', token: token, body: {'score': score, ...log.toJson()});
    expect(status, 200, reason: '$body');
    final ghost = (jsonDecode((await http.get(base.resolve('/api/ghost'))).body) as Map)['ghost'] as Map;
    expect(ghost['version'], latestMountainVersion);
  });
}

/// Plays a ghost from the API to its end.
abstract final class ReplayClimberCheck {
  static int finalScore(Map ghost) {
    final r = ReplayClimber(Mountain(ghost['seed'] as int), (ghost['inputs'] as List).cast<int>());
    for (var f = 0; f < (ghost['frames'] as int); f++) {
      r.step();
    }
    return r.climber.score;
  }
}
