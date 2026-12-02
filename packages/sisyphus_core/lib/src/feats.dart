import 'game.dart';

/// Something a climber has done. Each feat gives a title that can be shown
/// beside the name; some also unlock a skin (see [Skin.unlockedBy]).
class Feat {
  const Feat(this.id, this.title, this.goal);

  final String id;

  /// Shown beside the name once chosen.
  final String title;

  /// What it takes.
  final String goal;
}

const feats = [
  Feat('first-climb', 'Pebble Pusher', 'Finish your first climb.'),
  Feat('wall', 'Through the Wall', 'Steer through a wall (they start at 60 m).'),
  Feat('hundred', 'Centurion', 'Reach 100 m in one climb.'),
  Feat('two-hundred', 'Above the Clouds', 'Reach 200 m in one climb.'),
  Feat('total-1000', 'The Persistent', 'Push 1,000 m in total.'),
  Feat('total-10000', 'Mountain-Worn', 'Push 10,000 m in total.'),
  Feat('streak-3', 'Returning', 'Climb three days in a row.'),
  Feat('streak-7', 'Every Dawn Again', 'Climb seven days in a row.'),
  Feat('carver', 'Carver', 'Carve words into the mountain.'),
  Feat('podium', 'Of the Week', 'Finish a week in the top three.'),
];

Feat? featById(String id) {
  for (final f in feats) {
    if (f.id == id) return f;
  }
  return null;
}

/// What a climber has done so far, as far as feats are concerned.
class FeatProgress {
  const FeatProgress({
    this.runs = 0,
    this.best = 0,
    this.totalMeters = 0,
    this.streak = 0,
    this.walls = 0,
  });

  final int runs;
  final int best;
  final int totalMeters;
  final int streak; // days in a row
  final int walls; // most walls passed in one climb
}

/// The feats [p] has earned by climbing. Carving and the weekly podium are
/// awarded when they happen, not derived here.
Set<String> featsFor(FeatProgress p) => {
      if (p.runs > 0) 'first-climb',
      if (p.walls > 0) 'wall',
      if (p.best >= 100) 'hundred',
      if (p.best >= 200) 'two-hundred',
      if (p.totalMeters >= 1000) 'total-1000',
      if (p.totalMeters >= 10000) 'total-10000',
      if (p.streak >= 3) 'streak-3',
      if (p.streak >= 7) 'streak-7',
    };

/// How many walls lie below [height] on [mountain]: a climb that scored
/// [height] got through every one of them.
int wallsBelow(Mountain mountain, int height) =>
    mountain.inRange(0, height.toDouble()).whereType<Gate>().where((g) => g.y + ballRadius < height).length;

/// The UTC day [time] falls on, counted from the Unix epoch.
int dayOf(DateTime time) => (time.millisecondsSinceEpoch / (24 * 60 * 60 * 1000)).floor();
