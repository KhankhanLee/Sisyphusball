import 'package:flutter/material.dart';
import 'package:sisyphus_core/sisyphus_core.dart' show Skin;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'app_services.dart';
import 'copy.dart';
import 'data/api_client.dart';
import 'data/diagnostics.dart';
import 'data/models.dart';
import 'game/game_controller.dart';
import 'game/game_view.dart';
import 'models/goals.dart';
import 'models/screen_model.dart';
import 'payments/payment.dart';
import 'ui/screens/carve_dialog.dart';
import 'ui/screens/feats_screen.dart';
import 'ui/screens/guest_name_dialog.dart';
import 'ui/screens/hall_of_fame_screen.dart';
import 'ui/screens/nickname_dialog.dart';
import 'ui/screens/opening_screen.dart';
import 'ui/screens/shop_screen.dart';
import 'ui/screens/story_list_screen.dart';
import 'ui/screens/story_screen.dart';
import 'ui/screens/huds.dart';
import 'ui/screens/solo_result_screen.dart';
import 'ui/screens/title_screen.dart';
import 'ui/screens/versus_result_screen.dart';
import 'ui/theme.dart';
import 'ui/widgets/hint_banner.dart';

final diagnostics = Diagnostics();

void main() {
  diagnostics
    ..install()
    ..report('dart-start');
  runApp(const SisyphusApp());
  diagnostics
    ..reportFirstFrame()
    ..reportFrameCount()
    ..reportLayout();
}

class SisyphusApp extends StatelessWidget {
  const SisyphusApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: Copy.appName,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        builder: (context, child) => RepaintBoundary(
          key: diagnostics.captureKey,
          child: safeTypography(context, child),
        ),
        home: const GameShell(),
      );
}

/// The game surface is always on screen; the current screen floats above it.
class GameShell extends StatefulWidget {
  const GameShell({super.key, this.services});

  /// Injected in tests; otherwise created and started here.
  final AppServices? services;

  @override
  State<GameShell> createState() => _GameShellState();
}

class _GameShellState extends State<GameShell> {
  late final AppServices s =
      widget.services ?? AppServices(askGuestName: () => showGuestNameDialog(context), diagnostics: diagnostics);

  bool _askingNickname = false;

  @override
  void initState() {
    super.initState();
    s.player.addListener(_askNicknameIfNeeded);
    if (widget.services == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => s.start());
      _showOpeningOnce();
    }
  }

  @override
  void dispose() {
    s.player.removeListener(_askNicknameIfNeeded);
    if (widget.services == null) s.dispose();
    super.dispose();
  }

  static const _openingKey = 'opening-seen';

  /// The very first launch begins with the opening.
  Future<void> _showOpeningOnce() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_openingKey) ?? false) return;
      if (s.screens.screen == Screen.title) s.screens.openOpening();
    } catch (_) {}
  }

  Future<void> _openingDone() async {
    s.screens.showTitle();
    _askNicknameIfNeeded(); // held back during the opening
    try {
      await (await SharedPreferences.getInstance()).setBool(_openingKey, true);
    } catch (_) {}
  }

  /// A Pi player without a nickname picks one before playing.
  void _askNicknameIfNeeded() {
    if (_askingNickname || !s.player.needsNickname || s.screens.screen == Screen.opening) return;
    _askingNickname = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted) await _editNickname(required: true);
      _askingNickname = false;
    });
  }

  Future<void> _editNickname({bool required = false}) => showNicknameDialog(
        context,
        required: required,
        initial: required ? '' : s.player.username,
        save: (name) async {
          try {
            await s.auth.setNickname(name);
            return null;
          } on ApiException catch (e) {
            return e.message;
          } catch (_) {
            return Copy.signInFailed;
          }
        },
      );

  Future<void> _play(GameMode mode) async {
    await s.ensureCurrentMountain();
    s.game.start(mode);
  }

  void _openPage(String path) => launchUrl(serverBase.resolve(path)).ignore();

  Future<void> _carve() async {
    final price = s.carvings.price;
    final height = s.screens.lastScores.first;
    if (price == null) return;
    final text = await showCarveDialog(context, height: height, price: price);
    if (text == null || !mounted) return;
    try {
      await s.carve.check(text: text, height: height); // refused words never open the wallet
    } on ApiException catch (e) {
      _toast(e.status == 429 ? Copy.carveDailyLimit : Copy.carveRefused);
      return;
    } catch (_) {
      // could not ask: the server checks again when the payment is approved
    }
    s.screens.setCarving(carving: true);
    final outcome = await s.carve.carve(text: text, height: height, price: price);
    s.screens.setCarving(carving: false, carved: outcome == PaymentOutcome.completed);
    diagnostics.report('carve', outcome.name);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(switch (outcome) {
        PaymentOutcome.completed => Copy.carved,
        PaymentOutcome.cancelled => Copy.carveCancelled,
        PaymentOutcome.failed => Copy.carveFailed,
      }),
    ));
  }

  Future<void> _report(Carving carving) async {
    final ref = carving.ref;
    if (ref == null) return;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(Copy.reportTitle),
        content: Text('“${carving.text}”\n\n${Copy.reportBody}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(Copy.carveCancel)),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(Copy.report)),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    try {
      await s.carve.report(ref);
      _toast(Copy.reported);
    } catch (_) {
      _toast(Copy.reportFailed);
    }
  }

  Future<void> _wear(Skin skin) async {
    try {
      await s.shop.wear(skin);
    } on ApiException catch (e) {
      _toast(e.message);
    }
  }

  Future<void> _buy(Skin skin) async {
    final outcome = await s.shop.buy(skin);
    diagnostics.report('buy-skin', '${skin.id} ${outcome.name}');
    _toast(switch (outcome) {
      PaymentOutcome.completed => Copy.bought,
      PaymentOutcome.cancelled => Copy.buyCancelled,
      PaymentOutcome.failed => Copy.buyFailed,
    });
  }

  /// Seorin's story cutout (no backdrop) in the skin she wears, or her first one.
  String get _seorinCutout {
    final skin = s.looks.look.characterId == 'her' ? s.looks.look.skinId : 'her-exile';
    return 'assets/story/portraits/seorin-${skin.substring('her-'.length)}.webp';
  }

  Future<void> _chooseTitle(String? featId) async {
    try {
      final res = await s.api.post('/api/me/title', {'feat': featId});
      s.player.updateStanding(Standing.fromJson(res['standing'] as Map<String, dynamic>));
    } on ApiException catch (e) {
      _toast(e.message);
    }
  }

  void _toast(String message) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  void _home() {
    s.game.start(GameMode.idle);
    s.screens.showTitle();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(fit: StackFit.expand, children: [
        GameView(game: s.game, overlay: s.overlay),
        ListenableBuilder(
          listenable:
              Listenable.merge(
                  [s.screens, s.player, s.leaderboard, s.presence, s.carvings, s.looks, s.sprites, s.sfx, s.story, s.language]),
          builder: (context, _) => AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOutCubic,
            // the screen on its way out takes no touches: the first one belongs to the next
            transitionBuilder: (child, animation) => AnimatedBuilder(
              animation: animation,
              builder: (context, child) => IgnorePointer(
                ignoring: animation.status == AnimationStatus.reverse || animation.status == AnimationStatus.dismissed,
                child: child,
              ),
              child: FadeTransition(
                opacity: animation,
                child: ScaleTransition(scale: Tween(begin: 0.97, end: 1.0).animate(animation), child: child),
              ),
            ),
            child: KeyedSubtree(key: ValueKey(s.screens.screen), child: _screen()),
          ),
        ),
      ]),
    );
  }

  Widget _screen() => switch (s.screens.screen) {
        Screen.opening => OpeningScreen(onDone: _openingDone),
        Screen.title => TitleScreen(
            player: s.player,
            leaderboard: s.leaderboard,
            onSolo: () => _play(GameMode.solo),
            onVersus: () => _play(GameMode.versus),
            onHallOfFame: s.screens.openHallOfFame,
            onOpenPage: _openPage,
            onChangeNickname: _editNickname,
            onShop: s.screens.openShop,
            onFeats: s.screens.openFeats,
            onStory: s.story.chapters.isEmpty ? null : s.screens.openStoryList,
            storyHint: Copy.storyHint(s.story.unread(s.player.standing).length),
            muted: s.sfx.muted,
            onToggleSound: s.sfx.toggleMuted,
            onToggleLanguage: s.language.toggle,
            musicOff: s.sfx.musicOff,
            onToggleMusic: s.sfx.toggleMusic,
          ),
        Screen.solo => Stack(fit: StackFit.expand, children: [
            SoloHud(game: s.game, player: s.player, presence: s.presence),
            HintBanner(tutorial: s.tutorial),
          ]),
        Screen.versus => VersusHud(game: s.game),
        Screen.soloResult => SoloResultScreen(
            score: s.screens.lastScores.first,
            result: s.screens.lastResult,
            standing: s.player.standing,
            players: s.leaderboard.stats.players,
            refrain: s.screens.refrain,
            companion: (
              name: Copy.companionName(s.screens.companion),
              line: switch (Copy.companionLines(s.screens.companion, s.screens.companionMood)) {
                final lines => lines[s.screens.companionLine % lines.length],
              },
              avatar: s.screens.companion == 'sea' ? 'assets/story/portraits/sea.webp' : _seorinCutout,
            ),
            onAgain: () => _play(GameMode.solo),
            onHallOfFame: s.screens.openHallOfFame,
            onHome: _home,
            // not on the very first climb: that result is for what a fall means
            carvePrice: s.player.player?.guest == false && !s.screens.firstClimb ? s.carvings.price : null,
            carving: s.screens.carving,
            carved: s.screens.carved,
            onCarve: _carve,
            newChapter: s.story.unread(s.player.standing).firstOrNull?.title,
            onReadChapter: () => s.screens.openChapter(s.story.unread(s.player.standing).first.id),
            firstClimb: s.screens.firstClimb,
            nextChapterIn: s.story.metersToNextChapter(s.player.standing),
            goalFeat: nextGoalFeat(s.player.standing),
          ),
        Screen.versusResult => VersusResultScreen(
            scores: s.screens.lastScores,
            onAgain: () => _play(GameMode.versus),
            onHome: _home,
          ),
        Screen.shop => ShopScreen(
            looks: s.looks,
            sprites: s.sprites,
            signedIn: s.player.signedIn,
            onWear: _wear,
            onBuy: _buy,
            onBack: s.screens.showTitle,
          ),
        Screen.storyList => StoryListScreen(
            library: s.story,
            standing: s.player.standing,
            onRead: (c) => s.screens.openChapter(c.id),
            onBack: s.screens.showTitle,
          ),
        Screen.story => switch (s.story.byId(s.screens.chapterId ?? '')) {
            final chapter? => StoryScreen(
                key: ValueKey(chapter.id),
                chapter: chapter,
                library: s.story,
                fallbackPortraits: {'seorin': _seorinCutout},
                onDone: () {
                  s.story.markRead(chapter);
                  s.screens.closeChapter();
                },
              ),
            null => const SizedBox.shrink(),
          },
        Screen.feats => FeatsScreen(
            standing: s.player.standing,
            signedIn: s.player.signedIn && s.player.player?.guest == false,
            onChoose: _chooseTitle,
            onBack: s.screens.showTitle,
          ),
        Screen.hallOfFame => HallOfFameScreen(
            leaderboard: s.leaderboard,
            presence: s.presence,
            me: s.player.username,
            carvings: s.carvings.carvings,
            // reporting takes a Pi account; guests are cheap to make
            onReport: s.player.isPi ? _report : null,
            onBack: s.screens.closeHallOfFame,
          ),
      };
}
