import 'models/tutorial_model.dart';

/// Every user-facing sentence, in one place.
abstract final class Copy {
  // title
  static const appName = 'Sisyphusball';
  static const tagline = 'There is no summit. Push anyway.';
  static const checkingAccount = 'Checking your Pi account…';
  static const signInFailed = 'Could not sign in.';
  static const openInPiBrowser = 'Please open this game in the Pi Browser.';
  static const guest = 'Guest';
  static const playSolo = 'Push Alone';
  static const playSoloHint = 'Ranked';
  static const playVersus = 'Push Together';
  static const playVersusHint = '2P · one device';
  static const hallOfFame = 'Hall of Fame';
  static const privacy = 'Privacy';
  static const soundOn = 'Sound: on';

  // story
  static const story = 'Story';
  static const storySubtitle = 'Chapters open as you climb.';
  static const lockedChapter = 'Not yet';
  static const newChapter = 'New';
  static String storyHint(int unread) => unread > 0 ? '$unread new' : 'Chapters';
  static String readChapter(String title) => 'New chapter: $title';

  // feats and titles
  static const feats = 'Titles';
  static const featsHint = 'Feats';
  static const featsHeading = 'What you have done';
  static const featsSubtitle = 'Each feat gives a title. Choose one to show beside your name.';
  static const noTitle = 'No title';
  static const shown = 'Shown';
  static const show = 'Show';
  static const signInForFeats = 'Sign in with Pi to keep feats.';
  static String streak(int days) => days == 1 ? '1 day in a row' : '$days days in a row';
  static String newTitle(String title) => 'New title: $title';
  static String unlocks(String skin) => 'Unlocks the $skin skin';
  static String unlockBy(String goal) => 'Earn it: $goal';

  /// Shown when a climb ends because the will ran out.
  static const gaveUpRefrains = [
    'You waited. The stone did not.',
    'Your will ran out before the mountain did.',
    'The hands let go. The stone went home.',
  ];

  static String hint(Hint hint) => switch (hint) {
        Hint.hold => 'Hold anywhere to push the stone up',
        Hint.steer => 'Keep holding and slide left or right to steer',
        Hint.gate => 'A wall ahead: steer into the lit opening',
        Hint.will => 'Waiting wears down your will (the ring). New height restores it',
      };
  static const soundOff = 'Sound: off';
  static const terms = 'Terms';
  static const howTo = 'Hold to push the stone up. Let go and it rolls back down.\n'
      'Slide left or right while holding to steer around the rocks.\n'
      'Waiting wears down your will. Only new height restores it.\n'
      'Touch a sweeping rock and it tumbles all the way to the bottom.\n'
      '1 m = 1 point.';

  static String playerName(String name, {required bool isGuest}) => isGuest ? '$name ($guest)' : name;

  static String playerLine(String name, bool isGuest, String tier, int best) =>
      '${playerName(name, isGuest: isGuest)} · $tier${best > 0 ? ' · best ${best}m' : ''}';

  static String worldLine(int players, int runs, int meters) =>
      '$players ${players == 1 ? 'person has' : 'people have'} pushed ${runs == 1 ? 'once' : '${_n(runs)} times'}, ${_n(meters)}m in all.\n'
      'Stones at the summit right now: 0';

  // guest sign-in
  static const guestDialogTitle = 'Play as Guest';
  static const guestDialogBody = 'Outside the Pi Browser you play as a guest. Choose a name.';
  static const guestNameHint = 'Your name';
  static const guestStart = 'Start';

  // nickname
  static const nicknameTitle = 'Choose your name';
  static const nicknameBody = 'This is the name other Pioneers see on the mountain and in the Hall of Fame. '
      'Your Pi username stays private.';
  static const nicknameHint = 'Nickname';
  static const nicknameRules = '2–16 letters, numbers, spaces, _ or -.';
  static const nicknameSave = 'Save';
  static const nicknameCancel = 'Cancel';
  static const changeNickname = 'Change name';

  // shop
  static const shop = 'Shop';
  static const shopHint = 'Looks';
  static const shopTitle = 'Who pushes the stone?';
  static const shopSubtitle = 'Looks change nothing about the climb. The stone falls the same.';
  static const shopClosed = 'Pi payments are not open here yet. Free looks can still be worn.';
  static const free = 'Free';
  static const wear = 'Wear';
  static const wearing = 'Wearing';
  static const bought = 'Yours now. It falls the same.';
  static const buyCancelled = 'Nothing was bought. No Pi was spent.';
  static const buyFailed = 'Could not buy. If Pi was spent, it will be finished at your next sign-in.';

  static String buyFor(double price) => _pi(price);

  // in-game
  static String hudLine(String tier, int best) => '$tier · best ${best}m';

  static String liveCount(int n) => n == 1 ? '1 person is pushing right now' : '$n people are pushing right now';

  // after a solo climb
  static const recording = 'Carving your record…';
  static const newBest = 'A new best. The stone is still at the bottom.';
  static const notRecorded = 'Not recorded — the server could not be reached.';
  static const noMoreTiers = 'No title left to earn. The stone is at the bottom all the same.';
  static const pushAgain = 'Push Again';
  static const home = 'Home';

  static String bestSoFar(int best) => 'Your best: ${best}m';

  static String recordFailed(Object error) => 'Not recorded: $error';

  static String nextTier(String name, int meters) => '${meters}m to “$name”';

  static String rank(int rank, int players) => 'Rank $rank of $players';

  static String lifetime(int meters, int runs) =>
      'You have pushed ${_n(meters)}m over $runs ${runs == 1 ? 'climb' : 'climbs'}.\n'
      'Every one of those stones is at the bottom.';

  // carve the mountain (Pi payments)
  static const carve = 'Carve the Mountain';
  static const carveTitle = 'Carve the Mountain';
  static const carveBody = 'Your stone has already rolled back. Your words will stay here, '
      'for every Pioneer who climbs past.';
  static const carveHint = 'A few words for the mountain';
  static const carveRules = 'Up to 40 characters. No links. It never changes your score.';
  static const carveCancel = 'Not now';
  static const carving = 'Waiting for your Pi wallet…';
  static const carved = 'Carved. The stone fell; the words stay.';
  static const carveCancelled = 'Nothing was carved. No Pi was spent.';
  static const carveFailed = 'Could not carve. If Pi was spent, it will be finished at your next sign-in.';
  static const carvedHere = 'Your words are on the mountain.';

  static String carveHintLine(double price) => '${_pi(price)} · words that stay';

  static String carveAt(int height) => 'At ${height}m';

  static String carveFor(double price) => 'Carve for ${_pi(price)}';

  static String _pi(double price) => '${price == price.roundToDouble() ? price.toInt() : price}π';

  // after a 2P round
  static const versusRefrain = 'Both stones have rolled back to the bottom.';
  static const versusDraw = 'A draw. Both at the bottom.';
  static const versusCoda = 'And both will push again.';
  static const pushTogetherAgain = 'Push Together Again';

  static String versusWinner(int player) => 'P$player pushed higher.';

  static String versusScores(int a, int b) => 'P1 ${a}m · P2 ${b}m';

  // hall of fame
  static const boardSubtitle = 'Updated live. Every stone is at the bottom.';
  static const thisWeek = 'This week';
  static const allTime = 'All time';
  static const emptyWeek = 'No one has climbed this week\'s mountain yet.';

  /// How long this week's mountain has left.
  static String newMountainIn(Duration left) {
    if (left.inDays >= 1) return 'A new mountain in ${left.inDays}d ${left.inHours % 24}h';
    if (left.inHours >= 1) return 'A new mountain in ${left.inHours}h ${left.inMinutes % 60}m';
    return 'A new mountain in ${left.inMinutes.clamp(1, 59)}m';
  }

  static String weekRank(int rank, int best) => 'This week\'s mountain: #$rank with ${best}m';
  static const statPlayers = 'Sisyphi';
  static const statMeters = 'Pushed together';
  static const statSummit = 'At the summit';
  static const emptyBoard = 'No one has pushed the stone yet.';
  static const pushingNow = 'Pushing right now';
  static const nobodyPushing = 'No one right now. The mountain is quiet.';
  static const back = 'Back';

  static String timesPushed(int n) => n == 1 ? 'pushed once' : 'pushed $n times';

  // markers drawn on the mountain
  static String myBestMarker(int best) => 'My best ${best}m';

  static String leaderMarker(String name) => '#1 $name';

  /// 12345 -> 12,345
  static String _n(int value) {
    final s = value.toString();
    final out = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
      out.write(s[i]);
    }
    return out.toString();
  }

  static String meters(int value) => '${_n(value)}m';

  static String count(int value) => _n(value);
}
