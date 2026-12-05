import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shelf/shelf_io.dart' as io;
import 'package:sisyphus_core/sisyphus_core.dart';
import 'package:sisyphus_server/sisyphus_server.dart';
import 'package:test/test.dart';

void main() {
  const alice = Identity(uid: 'a', username: 'alice');
  const bob = Identity(uid: 'b', username: 'bob');

  test('the mountain changes every Monday and runs count for their own week', () {
    var now = DateTime.utc(2026, 12, 2);
    final calendar = MountainCalendar(clock: () => now);
    final thisWeek = calendar.week, seed = calendar.seed;
    expect(calendar.endsAt, DateTime.utc(2026, 12, 7));
    expect(calendar.weekOfSeed(seed), thisWeek);
    expect(calendar.weekOfSeed(null), thisWeek);
    expect(calendar.weekOfSeed(12345), isNull);

    now = DateTime.utc(2026, 12, 7, 0, 1);
    expect(calendar.week, thisWeek + 1);
    expect(calendar.seed, isNot(seed));
    expect(calendar.weekOfSeed(seed), thisWeek, reason: 'a tab left open over Monday');

    now = DateTime.utc(2026, 12, 14);
    expect(calendar.weekOfSeed(seed), isNull);
  });

  test('the newest mountain (rockfalls, scree) starts in its first week; earlier weeks keep version 1', () {
    final calendar = MountainCalendar(newestFromWeek: 100, clock: () => DateTime.utc(2026, 12, 2));
    expect(calendar.versionOf(99), 1);
    expect(calendar.versionOf(100), latestMountainVersion);
    expect(MountainCalendar(clock: () => DateTime.utc(2026, 12, 2)).versionOf(weekOf(DateTime.utc(2026, 12, 2))), 1,
        reason: 'this week stays as it was');
    expect(MountainCalendar().versionOf(weekOf(DateTime.utc(2026, 12, 14))), latestMountainVersion);
    final now = MountainCalendar(newestFromWeek: 0);
    expect(now.versionOf(now.week), latestMountainVersion, reason: '0: at once, for a test server');
    expect(carefulClimb(Mountain(now.seed, latestMountainVersion), stopAt: warmUpHeight),
        greaterThanOrEqualTo(warmUpHeight));
  });

  test('without WEEKLY_MOUNTAIN the mountain never changes', () {
    final calendar = MountainCalendar(baseSeed: 42, weekly: false);
    expect(calendar.seed, 42);
    expect(calendar.week, 0);
    expect(calendar.endsAt, isNull);
  });

  test('the weekly ranking starts over each week; the all-time one does not', () {
    var now = DateTime.utc(2026, 12, 2);
    final calendar = MountainCalendar(clock: () => now);
    final scores = ScoreService(InMemoryScoreRepository(), calendar: calendar);
    scores.record(alice, 40);
    scores.record(bob, 25);
    scores.record(bob, 10);
    expect([for (final p in scores.leaderboard().weekTop) p.weekBest], [40, 25]);
    expect(scores.standingOf('b').weekRank, 2);

    now = DateTime.utc(2026, 12, 8);
    expect(scores.leaderboard().weekTop, isEmpty);
    expect(scores.standingOf('a').weekBest, 0);
    scores.record(bob, 12);
    scores.record(alice, 30, week: calendar.week - 1); // last week's mountain, finished late
    final board = scores.leaderboard();
    expect([for (final p in board.weekTop) p.username], ['bob']);
    expect([for (final p in board.top) p.best], [40, 25]);
    final json = board.toJson();
    expect(json['week']['top'][0]['best'], 12);
    expect(json['week']['endsAt'], DateTime.utc(2026, 12, 14).millisecondsSinceEpoch);
  });

  group('HTTP', () {
    late HttpServer server;
    late SisyphusServer app;
    late Uri base;

    setUp(() async {
      app = SisyphusServer(
        config: const ServerConfig(allowGuests: true, replayCheck: false),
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

    Future<(int, Map<String, dynamic>)> call(String method, String path, {Object? body, String? token}) async {
      final req = http.Request(method, base.resolve(path))..headers['Content-Type'] = 'application/json';
      if (token != null) req.headers['Authorization'] = 'Bearer $token';
      if (body != null) req.body = jsonEncode(body);
      final res = await http.Response.fromStream(await req.send());
      return (res.statusCode, jsonDecode(res.body) as Map<String, dynamic>);
    }

    test('config names this week\'s mountain; runs on it are ranked for the week', () async {
      final (_, config) = await call('GET', '/api/config');
      expect(config['seed'], app.calendar.seed);
      expect(config['week'], app.calendar.week);
      expect(config['weekEndsAt'], app.calendar.endsAt!.millisecondsSinceEpoch);

      final (_, auth) = await call('POST', '/api/auth', body: {'guest': true, 'name': 'Wanderer'});
      final token = auth['token'] as String;
      final (gone, _) = await call('POST', '/api/runs', token: token, body: {'seed': config['seed'] + 1});
      expect(gone, 409);

      final (ok, run) = await call('POST', '/api/runs', token: token, body: {'seed': config['seed']});
      expect(ok, 200);
      expect(run['week'], config['week']);
      final (_, done) = await call('POST', '/api/runs/${run['runId']}/finish', token: token, body: {'score': 2});
      expect(done['standing']['weekBest'], 2);
      expect(done['standing']['weekRank'], 1);
      final (_, board) = await call('GET', '/api/leaderboard');
      expect(board['week']['top'][0]['best'], 2);
    });
  });

  test('a careful climber gets through the warm-up of the next weeks\' mountains', () {
    final calendar = MountainCalendar();
    for (var w = calendar.week; w < calendar.week + 4; w++) {
      expect(carefulClimb(Mountain(calendar.seedOf(w)), stopAt: warmUpHeight), greaterThanOrEqualTo(warmUpHeight));
    }
  });
}
