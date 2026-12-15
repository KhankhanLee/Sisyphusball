import 'package:sisyphus_core/sisyphus_core.dart' hide refrains;
import 'package:sisyphus_core/sisyphus_core.dart' as core show refrains;

import 'models/tutorial_model.dart';

/// The languages the game is written in.
enum Lang { en, ko }

/// Every user-facing sentence, in one place, in English and Korean.
///
/// [lang] is set by the language setting; widgets read these getters while
/// building, so a language change only needs a rebuild.
abstract final class Copy {
  static Lang lang = Lang.en;

  static bool get _ko => lang == Lang.ko;
  static String _t(String en, String ko) => _ko ? keepWords(ko) : en;

  /// Korean wraps between any two syllables, so a line could end in
  /// "다시 가" and the next start with "자.". Word joiners (U+2060, not
  /// drawn) inside each Korean word keep it whole: lines break at spaces.
  static String keepWords(String text) =>
      text.replaceAllMapped(_koreanWord, (m) => m[0]!.runes.map(String.fromCharCode).join('\u2060'));
  static final _koreanWord = RegExp(r'\S*[\uAC00-\uD7A3]\S*');
  static List<String> _keepAll(List<String> lines) => [for (final l in lines) keepWords(l)];

  // language
  static String get languageLink => _t('Language: English', '언어: 한국어');

  // title
  static const appName = 'Sisyphusball';
  static String get tagline => _t('There is no summit. Push anyway.', '정상은 없다. 그래도 민다.');
  static String get checkingAccount => _t('Checking your Pi account…', 'Pi 계정을 확인하는 중…');
  static String get signInFailed => _t('Could not sign in.', '로그인하지 못했어요.');
  static String get openInPiBrowser => _t('Please open this game in the Pi Browser.', 'Pi Browser에서 열어 주세요.');
  static String get guest => _t('Guest', '게스트');
  static String get playSolo => _t('Push Alone', '혼자 밀기');
  static String get playSoloHint => _t('Ranked', '랭킹');
  static String get playVersus => _t('Push Together', '함께 밀기');
  static String get playVersusHint => _t('2P · one device', '2인 · 한 기기');
  static String get hallOfFame => _t('Hall of Fame', '명예의 전당');
  static String get privacy => _t('Privacy', '개인정보');
  static String get soundOn => _t('Sound: on', '소리: 켬');
  static String get soundOff => _t('Sound: off', '소리: 끔');
  static String get musicOn => _t('Music: on', '음악: 켬');
  static String get musicOff => _t('Music: off', '음악: 끔');
  static String get terms => _t('Terms', '약관');
  static String get howTo => _t(
      'Hold to push the stone up. Let go and it rolls back down.\n'
          'Slide left or right while holding to steer around the rocks.\n'
          'Waiting wears down your will. Only new height restores it.\n'
          'Touch a sweeping rock and it tumbles all the way to the bottom.\n'
          '1 m = 1 point.',
      '꾹 누르면 돌을 밀어 올리고, 손을 떼면 굴러 내려가요.\n'
          '누른 채로 좌우로 밀면 바위를 피해 조종할 수 있어요.\n'
          '기다리면 의지가 닳아요. 새로운 높이만이 의지를 되살려요.\n'
          '쓸고 가는 바위에 닿으면 돌은 맨 아래까지 굴러가요.\n'
          '1m = 1점.');

  // story
  static String get story => _t('Story', '스토리');
  static String get storySubtitle => _t('Chapters open as you climb.', '오를수록 장이 열려요.');
  static String get lockedChapter => _t('Not yet', '아직');
  static String get newChapter => _t('New', '새 장');
  static String get skip => _t('Skip  »', '건너뛰기  »');
  static String storyHint(int unread) => unread > 0 ? _t('$unread new', '새 장 $unread개') : _t('Chapters', '장 목록');
  static String readChapter(String title) => _t('New chapter: $title', '새 장: $title');
  static String unlockRule({String? start, int? runs, int? best, int? total, String? feat}) {
    if (total != null) return _t('Push ${_n(total)}m in all', '누적 ${_n(total)}m를 밀면');
    if (runs != null) return runs == 1 ? _t('Finish a climb', '등반을 한 번 마치면') : _t('Finish $runs climbs', '등반을 $runs번 마치면');
    if (best != null) return _t('Reach ${best}m (${tierName(tierFor(best))})', '${best}m에 닿으면 (${tierName(tierFor(best))})');
    if (feat != null) {
      final title = featById(feat) == null ? feat : featTitle(featById(feat)!);
      return _t('Earn the title “$title”', '“$title” 칭호를 얻으면');
    }
    return _t('Open from the start', '처음부터 열림');
  }

  // feats and titles
  static String get feats => _t('Titles', '칭호');
  static String get featsHint => _t('Feats', '업적');
  static String get featsHeading => _t('What you have done', '지금까지 해낸 것');
  static String get featsSubtitle =>
      _t('Each feat gives a title. Choose one to show beside your name.', '업적마다 칭호를 하나씩 줘요. 이름 옆에 달 칭호를 고르세요.');
  static String get noTitle => _t('No title', '칭호 없이');
  static String get shown => _t('Shown', '표시 중');
  static String get show => _t('Show', '달기');
  static String get signInForFeats => _t('Sign in with Pi to keep feats.', '업적을 남기려면 Pi로 로그인하세요.');
  static String streak(int days) => _t(days == 1 ? '1 day in a row' : '$days days in a row', '$days일 연속');
  static String newTitle(String title) => _t('New title: $title', '새 칭호: $title');
  static String unlocks(String skin) => _t('Unlocks the $skin skin', '$skin 스킨 해금');
  static String unlockBy(String goal) => _t('Earn it: $goal', '얻는 법: $goal');

  static String featTitle(Feat f) => _ko ? keepWords(_featKo[f.id]?.$1 ?? f.title) : f.title;
  static String featGoal(Feat f) => _ko ? keepWords(_featKo[f.id]?.$2 ?? f.goal) : f.goal;
  static const _featKo = {
    'first-climb': ('조약돌 미는 이', '첫 등반을 마치세요.'),
    'wall': ('벽을 넘은 자', '벽의 틈을 통과하세요 (벽은 60m부터).'),
    'hundred': ('백 미터의 사람', '한 번에 100m에 닿으세요.'),
    'two-hundred': ('구름 위로', '한 번에 200m에 닿으세요.'),
    'total-1000': ('끈질긴 자', '누적 1,000m를 미세요.'),
    'total-10000': ('산에 닳은 자', '누적 10,000m를 미세요.'),
    'streak-3': ('돌아오는 자', '3일 연속으로 오르세요.'),
    'streak-7': ('매일 새벽 다시', '7일 연속으로 오르세요.'),
    'carver': ('새기는 자', '산에 글을 새기세요.'),
    'podium': ('이번 주의 사람', '한 주를 3위 안에서 마치세요.'),
  };

  // tiers (grand titles for a height)
  static String tierName(Tier t) => _ko ? keepWords(_tierKo[t.min]?.$1 ?? t.name) : t.name;
  static String tierMotto(Tier t) => _ko ? keepWords(_tierKo[t.min]?.$2 ?? t.motto) : t.motto;
  static const _tierKo = {
    0: ('바닥의 조약돌', '모든 것은 여기서 시작되고, 모든 것은 여기로 돌아온다.'),
    10: ('비탈의 견습생', '돌의 무게를 알게 되었다.'),
    25: ('언덕의 순례자', '길은 어디로도 이어지지 않는다. 그래도 걷는다.'),
    50: ('산허리의 수행자', '굴러떨어질 걸 안다. 그래도 다시 손을 얹는다.'),
    100: ('능선의 반항아', '부조리를 알고도 꺾이지 않는다.'),
    200: ('정상을 꿈꾸는 자', '정상은 보이지 않는다. 그래서 계속 오른다.'),
    400: ('신들의 골칫거리', '형벌이 더는 형벌 노릇을 하지 못한다.'),
    800: ('행복한 시시포스', '산정을 향한 투쟁 그 자체가 인간의 마음을 채우기에 충분하다.'),
  };

  // characters and skins
  static String characterName(Character c) => _ko ? (c.id == 'sea' ? '세아' : '서린') : c.name;
  static String skinName(Skin s) => _ko ? keepWords(_skinKo[s.id]?.$1 ?? s.name) : s.name;
  static String skinBlurb(Skin s) => _ko ? keepWords(_skinKo[s.id]?.$2 ?? s.blurb) : s.blurb;
  static const _skinKo = {
    'sea-analyst': ('분석가', '왜인지 알고 싶어 한다. 그래도 민다.'),
    'sea-dust': ('먼지', '천 미터가 코트에 배어들었다.'),
    'sea-night': ('밤', '일곱 번의 새벽, 같은 돌.'),
    'sea-laurel': ('월계관', '한 주짜리 왕관. 돌은 알아채지 못했다.'),
    'her-exile': ('유배', '유배될 때 입은 옷.'),
    'her-starlight': ('별빛', '없는 정상을 위해 차려입었다.'),
    'her-lilac': ('라일락', '짧은 유예. 오래가지 않는다.'),
    'her-herald': ('전령', '돌이 떨어지는 걸 지켜보라고 신들이 보냈다.'),
    'her-envoy': ('사절', '판결을 들고 온다. 바뀌지 않았다.'),
  };

  /// Shown each time the stone rolls back down.
  static List<String> get refrains => _ko
      ? _keepAll(const [
          '돌은 다시 바닥으로 굴러갔다.',
          '정상은 없다. 다시 밀어라.',
          '기록은 남고, 돌은 남지 않는다.',
          '신들은 이것이 형벌이라 믿었다.',
          '내려가는 길에 숨을 고르자.',
          '1점. 그리고 또 1점. 그게 전부이고, 그걸로 충분하다.',
          '순위는 오르고, 돌은 떨어진다.',
          '시시포스가 행복하다고 상상해야 한다. — 알베르 카뮈',
        ])
      : core.refrains;

  /// Shown when a climb ends because the will ran out.
  static List<String> get gaveUpRefrains => _ko
      ? _keepAll(const ['너는 기다렸고, 돌은 기다리지 않았다.', '산보다 의지가 먼저 다했다.', '손을 놓자 돌은 집으로 돌아갔다.'])
      : const [
          'You waited. The stone did not.',
          'Your will ran out before the mountain did.',
          'The hands let go. The stone went home.',
        ];

  static String hint(Hint hint) => switch (hint) {
        Hint.hold => _t('Hold anywhere to push the stone up', '아무 데나 꾹 눌러서 돌을 밀어 올리세요'),
        Hint.steer => _t('Keep holding and slide left or right to steer', '누른 채로 좌우로 밀어서 조종하세요'),
        Hint.gate => _t('A wall ahead: steer into the lit opening', '앞에 벽이 있어요. 빛나는 틈으로 조종하세요'),
        Hint.rockfall => _t('Rock falls in that column: wait for the dust to settle, or steer aside',
            '저 줄로 돌이 떨어져요. 먼지가 가라앉길 기다리거나 옆으로 피하세요'),
        Hint.scree => _t('Loose scree: the push is weak here', '자갈 비탈: 여기서는 미는 힘이 약해요'),
        Hint.will => _t('Waiting wears down your will (the ring). New height restores it',
            '기다리면 의지(고리)가 닳아요. 새로운 높이에 닿으면 다시 차요'),
      };

  static String playerName(String name, {required bool isGuest}) => isGuest ? '$name ($guest)' : name;

  static String playerLine(String name, bool isGuest, String tier, int best) =>
      '${playerName(name, isGuest: isGuest)} · $tier${best > 0 ? _t(' · best ${best}m', ' · 최고 ${best}m') : ''}';

  static String worldLine(int players, int runs, int meters) => _t(
      '$players ${players == 1 ? 'person has' : 'people have'} pushed ${runs == 1 ? 'once' : '${_n(runs)} times'}, ${_n(meters)}m in all.\n'
          'Stones at the summit right now: 0',
      '$players명이 ${_n(runs)}번 밀었고, 모두 합쳐 ${_n(meters)}m.\n'
          '지금 정상에 있는 돌: 0개');

  // guest sign-in
  static String get guestDialogTitle => _t('Play as Guest', '게스트로 하기');
  static String get guestDialogBody =>
      _t('Outside the Pi Browser you play as a guest. Choose a name.', 'Pi Browser 밖에서는 게스트로 해요. 이름을 정하세요.');
  static String get guestNameHint => _t('Your name', '이름');
  static String get guestStart => _t('Start', '시작');

  // nickname
  static String get nicknameTitle => _t('Choose your name', '이름을 정하세요');
  static String get nicknameBody => _t(
      'This is the name other Pioneers see on the mountain and in the Hall of Fame. Your Pi username stays private.',
      '다른 Pioneer들이 산과 명예의 전당에서 보게 될 이름이에요. Pi 사용자 이름은 공개되지 않아요.');
  static String get nicknameHint => _t('Nickname', '닉네임');
  static String get nicknameRules => _t('2–16 letters, numbers, spaces, _ or -.', '2~16자. 글자, 숫자, 공백, _ 또는 -.');
  static String get nicknameSave => _t('Save', '저장');
  static String get nicknameCancel => _t('Cancel', '취소');
  static String get changeNickname => _t('Change name', '이름 바꾸기');

  // shop
  static String get shop => _t('Shop', '상점');
  static String get shopHint => _t('Looks', '모습');
  static String get shopTitle => _t('Who pushes the stone?', '누가 돌을 밀까?');
  static String get shopSubtitle =>
      _t('Looks change nothing about the climb. The stone falls the same.', '모습은 등반에 아무 영향도 없어요. 돌은 똑같이 떨어져요.');
  static String get shopClosed => _t('Pi payments are not open here yet. Free looks can still be worn.',
      '여기서는 아직 Pi 결제를 받지 않아요. 무료 모습은 입을 수 있어요.');
  static String get free => _t('Free', '무료');
  static String get wear => _t('Wear', '입기');
  static String get wearing => _t('Wearing', '입는 중');
  static String get bought => _t('Yours now. It falls the same.', '이제 당신 거예요. 떨어지는 건 똑같아요.');
  static String get buyCancelled => _t('Nothing was bought. No Pi was spent.', '아무것도 사지 않았어요. Pi도 쓰지 않았어요.');
  static String get buyFailed => _t('Could not buy. If Pi was spent, it will be finished at your next sign-in.',
      '사지 못했어요. Pi가 나갔다면 다음 로그인 때 마무리돼요.');

  static String buyFor(double price) => _pi(price);

  // in-game
  static String hudLine(String tier, int best) => _t('$tier · best ${best}m', '$tier · 최고 ${best}m');

  static String liveCount(int n) =>
      _t(n == 1 ? '1 person is pushing right now' : '$n people are pushing right now', '지금 $n명이 밀고 있어요');

  // after a solo climb
  static String get recording => _t('Carving your record…', '기록을 새기는 중…');
  static String get newBest => _t('A new best. The stone is still at the bottom.', '최고 기록. 돌은 여전히 바닥에 있다.');
  static String get notRecorded => _t('Not recorded — the server could not be reached.', '기록되지 않았어요. 서버에 닿지 못했어요.');
  static String get noMoreTiers =>
      _t('No title left to earn. The stone is at the bottom all the same.', '더 얻을 이름이 없어요. 그래도 돌은 바닥에 있어요.');
  static String get pushAgain => _t('Push Again', '다시 밀기');
  static String get home => _t('Home', '처음으로');

  static String bestSoFar(int best) => _t('Your best: ${best}m', '최고 기록: ${best}m');

  static String recordFailed(Object error) => _t('Not recorded: $error', '기록되지 않음: $error');

  static String nextTier(String name, int meters) => _t('${meters}m to “$name”', '“$name”까지 ${meters}m');

  static String rank(int rank, int players) => _t('Rank $rank of $players', '$players명 중 $rank위');

  // what a fall leaves behind
  static String get whatStays => _t('What stays', '남는 것');
  static String get totalPushed => _t('Total distance pushed', '지금까지 밀어 올린 거리');
  static String climbs(int runs) => _t('$runs ${runs == 1 ? 'climb' : 'climbs'}', '$runs번의 등반');
  static String get firstFallLesson => _t(
      'When the stone falls, the climb\'s height goes back to zero.\nThe distance you pushed never does.',
      '돌이 떨어지면 이번 판 높이는 0으로 돌아가요.\n하지만 밀어 올린 거리는 절대 줄지 않아요.');
  static String get totalNeverFalls =>
      _t('Every stone is at the bottom. This number never goes down.', '돌은 모두 바닥에 있어요. 이 숫자만은 줄지 않아요.');
  static String nextChapterIn(int meters) =>
      _t('Next chapter of the story in ${_n(meters)}m', '다음 이야기까지 ${_n(meters)}m');

  /// The next thing to aim for, while the player is still finding their feet.
  static String goal(String featId) => switch (featId) {
        'wall' => _t('Goal: steer through a wall (from 60m)', '목표: 벽의 틈 통과하기 (60m부터)'),
        'hundred' => _t('Goal: reach 100m', '목표: 100m 도달하기'),
        _ => _t('Goal: reach 200m', '목표: 200m 도달하기'),
      };

  // carve the mountain (Pi payments)
  static String get carve => _t('Carve the Mountain', '산에 새기기');
  static String get carveTitle => carve;
  static String get carveBody => _t(
      'Your stone has already rolled back. Your words will stay here, for every Pioneer who climbs past.',
      '돌은 이미 굴러 내려갔어요. 당신의 말은 여기 남아, 지나가는 모든 Pioneer가 보게 돼요.');
  static String get carveHint => _t('A few words for the mountain', '산에 남길 몇 마디');
  static String get carveRules =>
      _t('Up to 40 characters. No links. It never changes your score.', '40자까지. 링크는 안 돼요. 점수는 바뀌지 않아요.');
  static String get carveCancel => _t('Not now', '나중에');
  static String get carving => _t('Waiting for your Pi wallet…', 'Pi 지갑을 기다리는 중…');
  static String get carved => _t('Carved. The stone fell; the words stay.', '새겼어요. 돌은 떨어졌지만 말은 남아요.');
  static String get carveCancelled => _t('Nothing was carved. No Pi was spent.', '아무것도 새기지 않았어요. Pi도 쓰지 않았어요.');
  static String get carveFailed => _t('Could not carve. If Pi was spent, it will be finished at your next sign-in.',
      '새기지 못했어요. Pi가 나갔다면 다음 로그인 때 마무리돼요.');
  static String get carveRefused => _t('Those words cannot be carved. No links, contacts, ads or abuse.',
      '그 말은 새길 수 없어요. 링크, 연락처, 광고, 욕설은 안 돼요.');
  static String get carveDailyLimit =>
      _t('Three carvings a day at most. Come back tomorrow.', '하루에 세 번까지 새길 수 있어요. 내일 다시 와 주세요.');
  static String get carvingsTab => _t('Carvings', '새겨진 말');
  static String get noCarvings => _t('Nothing carved yet.', '아직 새겨진 말이 없어요.');
  static String get report => _t('Report', '신고');
  static String get reportTitle => _t('Report these words?', '이 말을 신고할까요?');
  static String get reportBody => _t(
      'Report carvings with abuse, ads, contacts or harassment. Three reports hide them until they are reviewed.',
      '욕설, 광고, 연락처, 괴롭힘이 담긴 말을 신고해 주세요. 세 명이 신고하면 검토 전까지 숨겨져요.');
  static String get reported => _t('Reported. Thank you.', '신고했어요. 고마워요.');
  static String get reportFailed => _t('Could not report it.', '신고하지 못했어요.');
  static String carvingBy(String name, int height) => _t('$name · ${height}m', '$name · ${height}m');

  static String get carvedHere => _t('Your words are on the mountain.', '당신의 말이 산에 있어요.');

  static String carveHintLine(double price) => _t('${_pi(price)} · words that stay', '${_pi(price)} · 남는 말');

  static String carveAt(int height) => _t('At ${height}m', '${height}m 지점');

  static String carveFor(double price) => _t('Carve for ${_pi(price)}', '${_pi(price)}로 새기기');

  static String _pi(double price) => '${price == price.roundToDouble() ? price.toInt() : price}π';

  // after a 2P round
  static String get versusRefrain => _t('Both stones have rolled back to the bottom.', '두 돌 모두 바닥으로 굴러갔다.');
  static String get versusDraw => _t('A draw. Both at the bottom.', '무승부. 둘 다 바닥에.');
  static String get versusCoda => _t('And both will push again.', '그리고 둘 다 다시 밀 것이다.');
  static String get pushTogetherAgain => _t('Push Together Again', '다시 함께 밀기');

  static String versusWinner(int player) => _t('P$player pushed higher.', 'P$player이(가) 더 높이 밀었어요.');

  static String versusScores(int a, int b) => 'P1 ${a}m · P2 ${b}m';

  // hall of fame
  static String get boardSubtitle => _t('Updated live. Every stone is at the bottom.', '실시간으로 바뀌어요. 모든 돌은 바닥에 있어요.');
  static String get thisWeek => _t('This week', '이번 주');
  static String get allTime => _t('All time', '전체');
  static String get emptyWeek => _t('No one has climbed this week\'s mountain yet.', '이번 주 산에는 아직 아무도 오르지 않았어요.');

  /// How long this week's mountain has left.
  static String newMountainIn(Duration left) {
    final d = left.inDays, h = left.inHours % 24, m = left.inMinutes % 60;
    if (d >= 1) return _t('A new mountain in ${d}d ${h}h', '새 산까지 $d일 $h시간');
    if (left.inHours >= 1) return _t('A new mountain in ${left.inHours}h ${m}m', '새 산까지 ${left.inHours}시간 $m분');
    final mins = left.inMinutes.clamp(1, 59);
    return _t('A new mountain in ${mins}m', '새 산까지 $mins분');
  }

  static String weekRank(int rank, int best) => _t('This week\'s mountain: #$rank with ${best}m', '이번 주 산: ${best}m로 $rank위');
  static String get statPlayers => _t('Sisyphi', '시시포스들');
  static String get statMeters => _t('Pushed together', '함께 민 거리');
  static String get statSummit => _t('At the summit', '정상의 돌');
  static String get emptyBoard => _t('No one has pushed the stone yet.', '아직 아무도 돌을 밀지 않았어요.');
  static String get pushingNow => _t('Pushing right now', '지금 미는 중');
  static String get nobodyPushing => _t('No one right now. The mountain is quiet.', '지금은 아무도 없어요. 산이 조용해요.');
  static String get back => _t('Back', '뒤로');

  static String timesPushed(int n) => _t(n == 1 ? 'pushed once' : 'pushed $n times', '$n번 밀었음');

  // companions: Seorin and Sea comment on the climb that just ended
  static String companionName(String who) => who == 'sea' ? _t('Sea', '세아') : _t('Seorin', '서린');

  /// Lines for [who] ('seorin' or 'sea') after a climb that ended [how]:
  /// crash (on a rock), rockfall, gate, close (just short of the best),
  /// gaveUp, best, struggling (three short climbs in a row), memory (after
  /// chapter 1: what happened in it) or first (the very first climb).
  static List<String> companionLines(String who, String how) {
    final ko = _ko;
    final lines = switch ((who, how)) {
      ('seorin', 'first') => ko ? ['잃은 건 숫자야. 길이 아니고. 다시 가자.'] : ['We lose the number. Not the way. Again.'],
      ('seorin', 'rockfall') => ko
          ? ['위에서 떨어진 거야. 우리 탓은 아니지만, 우리 0이야.', '다음엔 먼지를 봐. 돌보다 먼저 알려 줘.']
          : ['It fell from above. Not our fault. Still our zero.', 'Watch the dust next time. It falls before the rock does.'],
      ('sea', 'rockfall') => ko
          ? ['낙석 줄이야. 먼지가 먼저, 돌이 나중. 시간 재 놨어.', '위에서 누가 놓쳤고, 이번엔 우리가 놓쳤네.']
          : ['A rockfall column. Dust first, rock second. I timed it.', 'Someone up there lost theirs. Now we lost ours.'],
      ('seorin', 'gate') => ko
          ? ['틈은 있었어. 다음엔 더 일찍 찾자.', '벽은 안 움직여. 대부분은. 미리 맞춰 두자.']
          : ['The gap was there. We find it sooner next time.', 'Walls don\'t move. Mostly. Line up early.'],
      ('sea', 'gate') => ko
          ? ['틈을 돌 하나 차이로 놓쳤어. 말 그대로.', '벽 앞에서 꺾지 말고, 벽 전에 꺾어.']
          : ['Missed the opening by one stone\'s width. Literally.', 'Steer before the wall, not at it.'],
      ('seorin', 'close') => ko
          ? ['그만큼 가까웠어. 산도 알아챘을걸.', '거의 다 왔어. \'거의\'도 방향이야.']
          : ['That close. The mountain noticed.', 'Almost. Almost is a direction.'],
      ('sea', 'close') => ko
          ? ['최고 기록까지 몇 미터. 통계적으로는 다음 판이야.', '너무 가까워서 그래프 그리다 멈출 뻔했어.']
          : ['A few meters short of your best. Statistically, next time.', 'So close I almost stopped graphing.'],
      ('seorin', 'memory') => ko
          ? ['핍이었으면 저 돌도 주워 갔겠지.', '모로우는 또 바닥이야. 그래도 같은 돌이야.']
          : ['Pip would have picked that one up.', 'Morrow\'s at the bottom again. Same stone.'],
      ('sea', 'memory') => ko
          ? ['옛 돌 얘기만 나오면 브램이 조용해져. 이상하지 않아?', '아키비스트한테선 아직 답이 없어. 날짜 세는 중이야.']
          : ['Bram goes quiet whenever old stones come up. Odd, no?', 'Still no word from the Archivists. I\'m counting days.'],
      ('seorin', 'best') => ko ? ['어제보다 높아. 좋아.', '가까워졌어. 계속 가자.'] : ['Higher than yesterday. Good.', 'Closer. Keep moving.'],
      ('sea', 'best') => ko
          ? ['신기록. 통계적으로 보면 내 덕이야.', '해발 0에 조금 가까워졌어. 아직 0은 아니지만.']
          : ['New record. Statistically, you\'re welcome.', 'Closer to zero. Still not zero.'],
      ('seorin', 'gaveUp') => ko
          ? ['손을 놓았네. 그럴 때도 있어. 다시 들자.', '거기서 너무 오래 멈춰 있지 마.']
          : ['You let go. It happens. Pick it up again.', 'Don\'t stand still too long up there.'],
      ('sea', 'gaveUp') => ko
          ? ['이 산에서 기다리는 건 공짜가 아니야. 확인했어.', '산보다 의지가 먼저 닳아.']
          : ['Waiting isn\'t free on this mountain. I checked.', 'The will runs out faster than the mountain does.'],
      ('seorin', 'struggling') => ko
          ? ['숨 쉬어. 그리고 밀어.', '산은 어디 안 가. 우리도.']
          : ['Breathe. Then push.', 'The mountain isn\'t going anywhere. Neither are we.'],
      ('sea', 'struggling') => ko
          ? ['괜찮아, 괜찮아. 산이 무례한 거야.', '세 번 연속이네. 뭐라는 거 아니야. 그래프 그리는 중이야.']
          : ['Okay. Okay. The mountain is just being rude.', 'Three in a row. I\'m not judging. I\'m graphing.'],
      ('sea', _) => ko
          ? ['북쪽 사면에서 굴러온 궤적이야. 적어 둘게.', '위에서 누가 놓친 거야. 기록해 둘게.']
          : ['Trajectory from the north face. I\'m writing that down.', 'Someone above us lost that one. Noted.'],
      _ => ko ? ['그럼, 다시.', '잃은 건 숫자야. 길이 아니고.'] : ['Again, then.', 'We lose the number. Not the way.'],
    };
    return ko ? _keepAll(lines) : lines;
  }

  // the opening, on the very first launch
  static List<String> get openingLines => _ko
      ? _keepAll(const [
          '신들은 시시포스에게\n돌을 산 위로 밀어 올리는 형벌을 내렸다.',
          '정상에 닿을 무렵이면\n돌은 언제나 다시 굴러 내려갔다.',
          '영원히.',
          '이것은 그의 산이다.\n이제는 당신의 산이다.',
        ])
      : const [
          'The gods condemned Sisyphus\nto push a stone up a mountain.',
          'Each time it neared the top,\nit rolled back down.',
          'Forever.',
          'This was his mountain.\nNow it is yours.',
        ];
  static String get tapToBegin => _t('Tap to begin', '탭하여 시작');

  static String get newBestToast => _t('New best!', '최고 기록 경신!');
  static String newRank(String tier) => _t('New rank: $tier', '새 등급: $tier');

  // zones of the mountain
  static String zoneName(int zone) => switch (zone) {
        0 => _t('I · The Foothills', 'I · 산기슭'),
        1 => _t('II · The Cliffs', 'II · 절벽'),
        2 => _t('III · Above the Clouds', 'III · 구름 위'),
        3 => _t('IV · The Starfield', 'IV · 별밭'),
        _ => _t('V · No Summit', 'V · 정상은 없다'),
      };
  static String zoneLine(int zone) => switch (zone) {
        0 => _t('Every climb begins here.', '모든 등반은 여기서 시작된다.'),
        1 => _t('The wind turns cold. The walls begin.', '바람이 차가워진다. 벽이 시작된다.'),
        2 => _t('The world below is gone under the clouds.', '아래 세상은 구름에 묻혔다.'),
        3 => _t('Night. The stars watch the stone.', '밤. 별들이 돌을 지켜본다.'),
        _ => _t('There was never a top. Push anyway.', '정상은 처음부터 없었다. 그래도 민다.'),
      };

  // the week's best, raced as a ghost
  static String ghostLabel(String name) => '#1 $name';
  static String ghostAhead(String name, int m) => _t('$name ▲ ${m}m ahead', '$name ▲ ${m}m 앞');
  static String ghostBehind(String name, int m) => _t('$name ▼ ${m}m behind', '$name ▼ ${m}m 뒤');
  static String ghostWaited(double seconds) {
    final s = seconds.toStringAsFixed(1);
    return _t('waited ${s}s', '$s초 기다림');
  }

  // markers drawn on the mountain
  static String myBestMarker(int best) => _t('My best ${best}m', '내 최고 ${best}m');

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

