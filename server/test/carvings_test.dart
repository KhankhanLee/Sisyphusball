import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shelf/shelf_io.dart' as io;
import 'package:sisyphus_core/sisyphus_core.dart';
import 'package:sisyphus_server/sisyphus_server.dart';
import 'package:test/test.dart';

/// Pi's payments API as a map of payment id -> payment.
class FakePi implements PiPayments {
  final payments = <String, Map<String, dynamic>>{};
  final approved = <String>[];
  final completed = <String>[];
  final cancelled = <String>[];

  void add(String id, {String uid = 'alice', num amount = 1, Object? meta, String? txid}) => payments[id] = {
        'identifier': id,
        'user_uid': uid,
        'amount': amount,
        'direction': 'user_to_app',
        'metadata': meta ?? {'kind': 'carve', 'text': 'Still pushing.', 'height': 20},
        'status': {'cancelled': false, 'user_cancelled': false},
        'transaction': txid == null ? null : {'txid': txid, 'verified': true},
      };

  @override
  Future<Map<String, dynamic>> get(String id) async => payments[id] ?? (throw StateError('no such payment'));

  @override
  Future<void> approve(String id) async => approved.add(id);

  @override
  Future<void> complete(String id, String txid) async {
    await Future<void>.delayed(Duration.zero); // a round trip, so two calls can overlap
    completed.add(id);
  }

  @override
  Future<void> cancel(String id) async => cancelled.add(id);
}

void main() {
  group('cleanCarvingText', () {
    test('trims and collapses spaces', () => expect(cleanCarvingText('  Still   pushing. '), 'Still pushing.'));
    test('rejects empty, too long, links and control characters', () {
      expect(cleanCarvingText(''), isNull);
      expect(cleanCarvingText('   '), isNull);
      expect(cleanCarvingText('x' * 41), isNull);
      expect(cleanCarvingText('x' * 40), 'x' * 40);
      expect(cleanCarvingText('visit https://spam.example'), isNull);
      expect(cleanCarvingText('go to spam.com now'), isNull);
      expect(cleanCarvingText('www.spam'), isNull);
      expect(cleanCarvingText('abc\u202Edef'), isNull);
      expect(cleanCarvingText(42), isNull);
    });
    test('keeps non-Latin text', () => expect(cleanCarvingText('정상은 없다'), '정상은 없다'));
  });

  group('carvingProblem', () {
    test('lets ordinary words through', () {
      for (final ok in ['Still pushing.', '정상은 없다', 'One must imagine Sisyphus happy', 'Week 2972, 140m']) {
        expect(carvingProblem(ok), isNull, reason: ok);
      }
    });
    test('refuses abuse, ads, contacts and mentions, however they are spaced', () {
      for (final bad in ['f u c k this', '시 발', '카지노 가입', 'join my Telegram', '010-1234-5678', 'thanks @bob']) {
        expect(carvingProblem(bad), isNotNull, reason: bad);
      }
    });
    test('takes extra words from the operator', () {
      expect(carvingProblem('buy pinecoin', blocked: ['pinecoin']), isNotNull);
    });
  });

  group('moderation', () {
    final now = DateTime.utc(2026, 12, 13, 12);
    late CarvingStore store;
    late CarvingService service;
    const alice = Identity(uid: 'pi:alice', username: 'alice');
    Identity pioneer(int i) => Identity(uid: 'pi:p$i', username: 'p$i');

    setUp(() {
      store = CarvingStore();
      service = CarvingService(store, price: 1, bestOf: (_) => 50, now: () => now);
    });

    Future<Carving> carve(String id, {Identity who = alice, Duration ago = Duration.zero}) async {
      final c = Carving(
          id: id, uid: who.uid, username: who.username, height: 9, text: 'hi', at: now.subtract(ago).millisecondsSinceEpoch);
      await store.add(c);
      return c;
    }

    test('three carvings a day at most, refused before any wallet opens', () async {
      await carve('a', ago: const Duration(hours: 30)); // yesterday's does not count
      await carve('b');
      await carve('c');
      expect(service.check(alice, {'text': 'one more', 'height': 9}).text, 'one more');
      await carve('d');
      expect(() => service.check(alice, {'text': 'one more', 'height': 9}),
          throwsA(isA<HttpError>().having((e) => e.status, 'status', 429)));
      expect(() => service.check(pioneer(1), {'text': 'casino night', 'height': 9}),
          throwsA(isA<HttpError>().having((e) => e.status, 'status', 400)));
    });

    test('three different reporters hide a carving; the same one twice counts once', () async {
      final c = await carve('a');
      final events = <ServerEvent>[];
      service.attach(CallbackObserver(events.add));
      await service.report(pioneer(1), c.ref);
      await service.report(pioneer(1), c.ref);
      await service.report(pioneer(2), c.ref);
      expect(service.carvings, hasLength(1));
      await service.report(pioneer(3), c.ref);
      expect(service.carvings, isEmpty);
      expect(service.everything.single.hidden, isTrue, reason: 'kept for review');
      expect(events.whereType<CarvingsChanged>().single.carvings, isEmpty);
    });

    test('guests, the carver and unknown refs cannot report', () async {
      final c = await carve('a');
      Future<void> report(Identity who, Object? ref) => service.report(who, ref);
      expect(() => report(const Identity(uid: 'guest:1', username: 'g', guest: true), c.ref),
          throwsA(isA<HttpError>().having((e) => e.status, 'status', 403)));
      expect(() => report(alice, c.ref), throwsA(isA<HttpError>().having((e) => e.status, 'status', 400)));
      expect(() => report(pioneer(1), 'nope'), throwsA(isA<HttpError>().having((e) => e.status, 'status', 404)));
    });

    test('an operator hides and restores', () async {
      final c = await carve('a');
      await service.setHidden(c.ref, hidden: true);
      expect(service.carvings, isEmpty);
      await service.setHidden(c.ref, hidden: false);
      expect(service.carvings, hasLength(1));
    });

    test('reports and hiding survive a restart', () async {
      final path = '${Directory.systemTemp.createTempSync('carvings').path}/carvings.json';
      final saved = CarvingStore(path: path);
      final s = CarvingService(saved, price: 1, bestOf: (_) => 50);
      await saved.add(Carving(id: 'a', uid: 'pi:alice', username: 'alice', height: 3, text: 'hi', at: 1));
      await s.report(pioneer(1), saved.all.single.ref);
      await s.setHidden(saved.all.single.ref, hidden: true);
      final again = CarvingStore(path: path);
      await again.load();
      expect(again.all.single.hidden, isTrue);
      expect(again.all.single.reporters, {'pi:p1'});
      expect(again.all.single.uid, 'pi:alice');
    });
  });

  group('CarvingService via PaymentDesk', () {
    late FakePi pi;
    late CarvingService service;
    late PaymentDesk desk;
    const alice = Identity(uid: 'pi:alice', username: 'alice');

    setUp(() {
      pi = FakePi();
      service = CarvingService(CarvingStore(), price: 1, bestOf: (uid) => uid == 'pi:alice' ? 30 : 0);
      desk = PaymentDesk(pi, [service]);
    });

    test('approves, completes and announces a valid carving', () async {
      final events = <ServerEvent>[];
      service.attach(CallbackObserver(events.add));
      pi.add('p1');
      await desk.approve(alice, 'p1');
      expect(pi.approved, ['p1']);

      pi.add('p1', txid: 'tx1');
      final result = await desk.complete(alice, 'p1', 'tx1');
      expect(result['carving'], containsPair('text', 'Still pushing.'));
      expect(result['carving'], containsPair('height', 20));
      expect(pi.completed, ['p1']);
      expect(events.whereType<CarvingsChanged>().single.carvings.single.username, 'alice');

      // completing again (e.g. an incomplete payment found at sign-in) is a no-op
      await desk.complete(alice, 'p1', 'tx1');
      expect(pi.completed, ['p1']);
      expect(service.carvings, hasLength(1));
    });

    test('two completions at once deliver once', () async {
      pi.add('p1', txid: 'tx1');
      await desk.approve(alice, 'p1');
      final both = await Future.wait([desk.complete(alice, 'p1', 'tx1'), desk.complete(alice, 'p1', 'tx1')]);
      expect(both.where((r) => r.containsKey('carving')), hasLength(1));
      expect(pi.completed, ['p1']);
      expect(service.carvings, hasLength(1));
    });

    test('an unfinished payment without a transaction is cancelled, and only by its payer', () async {
      pi
        ..add('stuck')
        ..add('paid', txid: 'tx')
        ..add('bobs', uid: 'bob');
      await desk.cancel(alice, 'stuck');
      expect(pi.cancelled, ['stuck']);
      Future<int> status(Future<void> f) => f.then((_) => 200, onError: (Object e) => (e as HttpError).status);
      expect(await status(desk.cancel(alice, 'paid')), 409, reason: 'has a transaction: complete it');
      expect(await status(desk.cancel(alice, 'bobs')), 403);
      expect(await status(desk.cancel(const Identity(uid: 'guest:1', username: 'g', guest: true), 'stuck')), 403);
      expect(pi.cancelled, ['stuck']);
      expect(service.carvings, isEmpty);
    });

    Future<int> statusOf(Future<void> f) => f.then((_) => 200, onError: (Object e) => (e as HttpError).status);

    test('refuses what it should not approve', () async {
      pi
        ..add('other', uid: 'bob')
        ..add('cheap', amount: 0.5)
        ..add('high', meta: {'kind': 'carve', 'text': 'too high', 'height': 31})
        ..add('link', meta: {'kind': 'carve', 'text': 'see spam.com', 'height': 5})
        ..add('kind', meta: {'kind': 'skin', 'text': 'x', 'height': 5});
      for (final id in ['other', 'cheap', 'high', 'link', 'kind']) {
        expect(await statusOf(desk.approve(alice, id)), greaterThanOrEqualTo(400), reason: id);
      }
      expect(pi.approved, isEmpty);
      expect(await statusOf(desk.approve(const Identity(uid: 'guest:1', username: 'g', guest: true), 'other')), 403);
    });

    test('will not complete without the matching transaction', () async {
      pi.add('p2');
      expect(await statusOf(desk.complete(alice, 'p2', 'tx-made-up')), 409);
      pi.add('p2', txid: 'tx2');
      expect(await statusOf(desk.complete(alice, 'p2', 'tx-other')), 409);
      expect(pi.completed, isEmpty);
      expect(service.carvings, isEmpty);
    });

    test('is off without an API key', () async {
      final off = PaymentDesk(null, [CarvingService(CarvingStore(), price: 1, bestOf: (_) => 99)]);
      expect(off.enabled, isFalse);
      expect(await statusOf(off.approve(alice, 'p')), 503);
    });
  });

  test('CarvingStore survives a restart', () async {
    final dir = await Directory.systemTemp.createTemp('carvings');
    final path = '${dir.path}/carvings.json';
    await CarvingStore(path: path).add(Carving(id: 'p', username: 'a', height: 3, text: 'hi', at: 1));
    final again = CarvingStore(path: path);
    await again.load();
    expect(again.all.single.text, 'hi');
    await dir.delete(recursive: true);
  });

  test('HTTP: carve end to end, then it shows in /api/carvings, /api/config and the live feed', () async {
    final pi = FakePi();
    final app = SisyphusServer(
      config: const ServerConfig(piApiKey: 'k'),
      repository: InMemoryScoreRepository(),
      verifyPiToken: (t) async => const Identity(uid: 'pi:alice', username: 'alice'),
      payments: pi,
      log: IOSink(StreamController<List<int>>().sink),
    );
    final server = await io.serve(app.handler, InternetAddress.loopbackIPv4, 0);
    final base = Uri.parse('http://127.0.0.1:${server.port}');
    Future<Map<String, dynamic>> call(String method, String path, {Object? body, String? token}) async {
      final req = http.Request(method, base.resolve(path))..headers['Content-Type'] = 'application/json';
      if (token != null) req.headers['Authorization'] = 'Bearer $token';
      if (body != null) req.body = jsonEncode(body);
      final res = await http.Response.fromStream(await req.send());
      return {'status': res.statusCode, ...jsonDecode(res.body) as Map<String, dynamic>};
    }

    try {
      expect((await call('GET', '/api/config'))['carvePrice'], 1);
      final token = (await call('POST', '/api/auth', body: {'accessToken': 'x'}))['token'] as String;
      app.scores.record(const Identity(uid: 'pi:alice', username: 'alice'), 25);

      pi.add('p9');
      expect((await call('POST', '/api/payments/approve', body: {'paymentId': 'p9'}, token: token))['status'], 200);
      expect((await call('POST', '/api/payments/approve', body: {'paymentId': 'p9'}))['status'], 401);
      pi.add('p9', txid: 't9');
      final done = await call('POST', '/api/payments/complete', body: {'paymentId': 'p9', 'txid': 't9'}, token: token);
      expect(done['status'], 200);
      expect(done['carving']['text'], 'Still pushing.');
      final list = await call('GET', '/api/carvings');
      expect((list['carvings'] as List).single, containsPair('height', 20));
      expect((list['carvings'] as List).single.containsKey('id'), isFalse, reason: 'payment ids stay private');

      expect((await call('POST', '/api/carvings/check', body: {'text': 'casino', 'height': 5}, token: token))['status'], 400);
      expect((await call('POST', '/api/carvings/check', body: {'text': 'again', 'height': 5}, token: token))['ok'], true);
      final ref = (list['carvings'] as List).single['ref'] as String;
      expect((await call('POST', '/api/carvings/report', body: {'ref': ref}, token: token))['status'], 400,
          reason: 'not your own');
      expect((await call('GET', '/api/admin/carvings'))['status'], 404, reason: 'no ADMIN_TOKEN: no admin routes');
    } finally {
      app.close();
      await server.close(force: true);
    }
  });

  test('HTTP: the operator lists and hides carvings with the admin token', () async {
    final store = CarvingStore();
    await store.add(Carving(id: 'p1', uid: 'pi:bob', username: 'bob', height: 4, text: 'hi', at: 1));
    final app = SisyphusServer(
      config: const ServerConfig(adminToken: 'sesame'),
      repository: InMemoryScoreRepository(),
      carvingStore: store,
      log: IOSink(StreamController<List<int>>().sink),
    );
    final server = await io.serve(app.handler, InternetAddress.loopbackIPv4, 0);
    final base = Uri.parse('http://127.0.0.1:${server.port}');
    Future<http.Response> admin(String method, String path, {String token = 'sesame', Object? body}) async {
      final req = http.Request(method, base.resolve(path))
        ..headers['Content-Type'] = 'application/json'
        ..headers['X-Admin-Token'] = token;
      if (body != null) req.body = jsonEncode(body);
      return http.Response.fromStream(await req.send());
    }

    try {
      expect((await admin('GET', '/api/admin/carvings', token: 'wrong')).statusCode, 403);
      final list = jsonDecode((await admin('GET', '/api/admin/carvings')).body)['carvings'] as List;
      expect(list.single, containsPair('reports', 0));
      final ref = list.single['ref'];
      expect((await admin('POST', '/api/admin/carvings/hide', body: {'ref': ref})).statusCode, 200);
      final public = jsonDecode((await http.get(base.resolve('/api/carvings'))).body)['carvings'] as List;
      expect(public, isEmpty);
    } finally {
      app.close();
      await server.close(force: true);
    }
  });
}
