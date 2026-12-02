import 'dart:io';

import 'package:sisyphus_server/sisyphus_server.dart';
import 'package:test/test.dart';

Ghost ghost(String name, int score, int week) =>
    Ghost(username: name, score: score, week: week, seed: 1, frames: 10, inputs: const [0, 1, 512]);

void main() {
  test('only a better climb replaces the week\'s ghost; old weeks are dropped; it survives a restart', () async {
    final dir = await Directory.systemTemp.createTemp('ghosts');
    addTearDown(() => dir.delete(recursive: true));
    final store = GhostStore(path: '${dir.path}/ghosts.json');
    expect(await store.offer(ghost('a', 30, 10)), isTrue);
    expect(await store.offer(ghost('b', 20, 10)), isFalse);
    expect(await store.offer(ghost('b', 31, 10)), isTrue);
    await store.offer(ghost('c', 5, 11));
    await store.offer(ghost('d', 5, 12));
    expect(store.of(10), isNull, reason: 'two weeks old');
    expect(store.of(11)!.username, 'c');

    final again = GhostStore(path: '${dir.path}/ghosts.json');
    await again.load();
    expect(again.of(12)!.username, 'd');
    expect(again.of(12)!.inputs, [0, 1, 512]);
  });
}
