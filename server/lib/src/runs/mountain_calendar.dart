import 'package:sisyphus_core/sisyphus_core.dart';

/// Which mountain is being climbed. With [weekly] on, a new one every week
/// (Monday 00:00 UTC), derived from [baseSeed]; otherwise always [baseSeed].
class MountainCalendar {
  MountainCalendar({
    this.baseSeed = defaultSeed,
    this.weekly = true,
    this.newestFromWeek = defaultNewestFromWeek,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final int baseSeed;
  final bool weekly;

  /// The first week whose mountain is the newest version (with rockfalls
  /// and scree); earlier weeks keep version 1. 0: every week.
  final int newestFromWeek;

  /// Monday 14 December 2026: the first week of version 2.
  static const defaultNewestFromWeek = 2972;

  /// The version of [week]'s mountain (see [latestMountainVersion]).
  int versionOf(int week) => week >= newestFromWeek ? latestMountainVersion : 1;
  final DateTime Function() _clock;
  final _seeds = <int, int>{};

  /// The time now, by this calendar's clock.
  DateTime get now => _clock();

  /// The current week; always 0 when the mountain never changes.
  int get week => weekly ? weekOf(_clock()) : 0;

  /// This week's mountain.
  int get seed => seedOf(week);

  /// When this week's mountain is replaced; null when it never is.
  DateTime? get endsAt => weekly ? weekStart(week + 1) : null;

  int seedOf(int week) {
    if (!weekly) return baseSeed;
    if (_seeds.length > 8) _seeds.clear();
    return _seeds.putIfAbsent(week, () => weeklySeed(baseSeed, week, version: versionOf(week)));
  }

  /// The week a run on [seed] counts for: this week's mountain, or last
  /// week's (a tab left open over Monday). Null for any other mountain.
  /// Without a seed (older clients), the run counts for this week.
  int? weekOfSeed(Object? seed) {
    final now = week;
    if (seed == null || seed == seedOf(now)) return now;
    if (weekly && seed == seedOf(now - 1)) return now - 1;
    return null;
  }
}
