// A new mountain every week. Weeks start on Monday 00:00 UTC and are
// numbered from the Unix epoch (a Thursday), so every server and client
// agrees on them without talking.

import 'careful_climber.dart';
import 'game.dart';

const _dayMs = 24 * 60 * 60 * 1000;

/// The number of the week that [time] falls in.
int weekOf(DateTime time) {
  final days = (time.millisecondsSinceEpoch / _dayMs).floor();
  return ((days + 3) / 7).floor(); // + 3: the epoch was a Thursday
}

/// When [week] begins (Monday 00:00 UTC).
DateTime weekStart(int week) => DateTime.fromMillisecondsSinceEpoch((week * 7 - 3) * _dayMs, isUtc: true);

/// The mountain of [week], derived from the server's [base] seed. Of the
/// candidate mountains for the week, the first whose warm-up a careful
/// climber gets through is chosen, so no week starts unfairly.
int weeklySeed(int base, int week, {int version = 1}) {
  final rng = Rng((base ^ (week * 0x9E3779B1)) & 0xffffffff);
  int candidate() => (rng.next() * 0x7fffffff).floor() + 1;
  var seed = candidate();
  for (var tries = 0; tries < 30; tries++) {
    if (carefulClimb(Mountain(seed, version), stopAt: warmUpHeight) >= warmUpHeight) return seed;
    seed = candidate();
  }
  return seed;
}
