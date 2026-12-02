import 'package:sisyphus_core/sisyphus_core.dart';
import 'package:test/test.dart';

void main() {
  test('feats have unique ids and titles that are not tier names', () {
    expect(feats.map((f) => f.id).toSet(), hasLength(feats.length));
    final tierNames = tiers.map((t) => t.name).toSet();
    expect(feats.where((f) => tierNames.contains(f.title)), isEmpty);
  });

  test('feats follow from progress', () {
    expect(featsFor(const FeatProgress()), isEmpty);
    expect(featsFor(const FeatProgress(runs: 1, best: 12, totalMeters: 12, streak: 1)), {'first-climb'});
    expect(
      featsFor(const FeatProgress(runs: 40, best: 230, totalMeters: 12000, streak: 8, walls: 5)),
      {'first-climb', 'wall', 'hundred', 'two-hundred', 'total-1000', 'total-10000', 'streak-3', 'streak-7'},
    );
  });

  test('earned skins cannot be bought and point at a real feat', () {
    final earned = skins.where((s) => s.unlockedBy != null).toList();
    expect(earned, isNotEmpty);
    for (final s in earned) {
      expect(s.free, isFalse);
      expect(s.price, 0);
      expect(featById(s.unlockedBy!), isNotNull);
    }
  });

  test('walls below a height are the ones a climb to that height got through', () {
    final m = Mountain(weeklySeed(defaultSeed, weekOf(DateTime.utc(2026, 12, 1))));
    m.ensure(200);
    final gates = m.obstacles.whereType<Gate>().toList();
    expect(wallsBelow(m, 59), 0);
    final first = gates.first.y;
    expect(wallsBelow(m, first.ceil() + 1), 1);
    expect(wallsBelow(m, 200), gates.where((g) => g.y + ballRadius < 200).length);
  });

  test('days are counted in UTC', () {
    expect(dayOf(DateTime.utc(2026, 12, 2, 23, 59)) + 1, dayOf(DateTime.utc(2026, 12, 3)));
  });
}
