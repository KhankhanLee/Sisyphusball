import 'package:sisyphus_core/sisyphus_core.dart';

import 'data/models.dart';
import 'game/scene.dart' show GameMode;

/// Every event in the app. All subjects emit (their own subtypes of) this one
/// sealed family and all observers accept it, which is what allows the n:m
/// wiring in `AppServices`: an observer attaches to as many subjects as it
/// needs and simply ignores the events it does not care about.
sealed class AppEvent {
  const AppEvent();
}

// ---- from AuthService ----

final class SignedIn extends AppEvent {
  const SignedIn(this.player, this.standing);

  final Player player;
  final Standing standing;
}

/// The player chose (or changed) their nickname.
final class NicknameChanged extends AppEvent {
  const NicknameChanged(this.player);

  final Player player;
}

final class SignInFailed extends AppEvent {
  const SignInFailed(this.reason);

  final String reason;
}

// ---- from GameController ----

final class RunStarted extends AppEvent {
  const RunStarted(this.mode);

  final GameMode mode;
}

final class StoneCrashed extends AppEvent {
  const StoneCrashed(this.lane, this.score, {this.gaveUp = false});

  final int lane;
  final int score;

  /// Not a rock: the climber's will ran out and the hands let go.
  final bool gaveUp;
}

/// A stone climbed past a new meter (one point).
final class MeterGained extends AppEvent {
  const MeterGained(this.lane, this.score);

  final int lane;
  final int score;
}

/// A climb reached a new zone of the mountain for the first time this run.
final class ZoneReached extends AppEvent {
  const ZoneReached(this.lane, this.zone);

  final int lane;
  final int zone;
}

/// Every stone of the run is back at the bottom.
final class RunEnded extends AppEvent {
  const RunEnded(this.mode, this.scores, [this.logs = const [], this.gaveUp = const [], this.causes = const []]);

  final GameMode mode;
  final List<int> scores; // one per lane

  /// What each player did, frame by frame (for the server to replay).
  final List<InputLog> logs;

  /// Per lane: the climb ended because the will ran out, not on a rock.
  final List<bool> gaveUp;

  /// Per lane: what the stone struck ('rock', 'gate', 'rockfall'), or null.
  final List<String?> causes;
}

// ---- from RunReporter ----

/// The server accepted a ranked run and gave it an id.
final class RunRegistered extends AppEvent {
  const RunRegistered(this.runId);

  final String runId;
}

final class RunRecorded extends AppEvent {
  const RunRecorded(this.result);

  final RunResult result;
}

// ---- from LiveFeed ----

final class BoardUpdated extends AppEvent {
  const BoardUpdated(this.top, this.stats, [this.week = const WeekBoard()]);

  final List<BoardEntry> top; // all time
  final WorldStats stats;
  final WeekBoard week;
}

final class PresenceUpdated extends AppEvent {
  const PresenceUpdated(this.climbers, this.count);

  final List<LiveClimber> climbers;
  final int count;
}

/// The words carved into the mountain changed.
final class CarvingsUpdated extends AppEvent {
  const CarvingsUpdated(this.carvings);

  final List<Carving> carvings;
}
