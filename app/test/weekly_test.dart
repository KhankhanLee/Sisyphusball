import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sisyphusball/app_services.dart';
import 'package:sisyphusball/data/api_client.dart';
import 'package:sisyphusball/events.dart';
import 'package:sisyphusball/game/game_controller.dart';

void main() {
  test('a run tells the server which mountain it is on; a stale mountain is replaced before the next run',
      () async {
    var seed = 111;
    final sentSeeds = <Object?>[];
    final api = ApiClient(
      client: MockClient((req) async {
        final path = req.url.path;
        Object body = {'ok': true};
        if (path == '/api/config') {
          body = {'seed': seed, 'week': 1, 'weekEndsAt': DateTime.utc(2026, 12, 7).millisecondsSinceEpoch};
        }
        if (path == '/api/runs') {
          sentSeeds.add((jsonDecode(req.body) as Map)['seed']);
          body = {'runId': 'r1', 'seed': seed, 'week': 1};
        }
        return http.Response(jsonEncode(body), 200);
      }),
    );
    final s = AppServices(askGuestName: () async => null, authStrategies: const [], api: api);
    await s.start();
    expect(s.game.seed, 111);

    s.reporter.onEvent(const RunStarted(GameMode.solo));
    await pumpEventQueue();
    expect(sentSeeds, [111]);

    seed = 222; // Monday came
    await s.ensureCurrentMountain(now: DateTime.utc(2026, 12, 6));
    expect(s.game.seed, 111, reason: 'the week is not over yet');
    await s.ensureCurrentMountain(now: DateTime.utc(2026, 12, 7, 0, 5));
    expect(s.game.seed, 222);
    s.dispose();
  });
}
