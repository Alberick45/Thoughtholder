import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../services/economy_config.dart';
import '../services/gamification_service.dart';
import '../navigation_service.dart';
import '../services/thought_bonus.dart';
import '../services/trivia_progress_service.dart';
import 'sort_game_service.dart';
import '../settings_service.dart';
import '../thought_provider.dart';
import 'algorithm_logic.dart' show algorithmLevelCount;
import 'algorithm_quest_screen.dart';
import 'arena/arena_campaign.dart' show arenaLevelCount;
import 'arena/arena_screen.dart';
import 'block_stack_game.dart';
import 'game_widgets.dart';
import 'progress_widgets.dart';
import 'quiz_game_screen.dart';
import 'speed_games.dart';
import 'lane_racer_game.dart';
import 'memory_match_screen.dart';
import 'pattern_echo_screen.dart';
import 'process_lab_screen.dart';
import 'task_sprint_screen.dart';
import 'profile_screen.dart';
import 'sort_game_screen.dart';
import 'trivia_screen.dart';
import 'daily_game.dart';
import 'revive_flow.dart';

/// The Games tab. Order matters: the big card at the top is the first thing the
/// eye lands on, then the mind games, and Sort (the one that earns coins) last.
class GamesMenuScreen extends StatefulWidget {
  const GamesMenuScreen({super.key});
  @override
  State<GamesMenuScreen> createState() => _GamesMenuScreenState();
}

class _GamesMenuScreenState extends State<GamesMenuScreen> with SingleTickerProviderStateMixin {
  int _rank = 1;
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));

  @override
  void initState() {
    super.initState();
    _load();
    // Make sure today's hearts exist before the first look at the menu.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SettingsService>().ensureTriviaLivesForToday(
          defaultLives: EconomyConfig.livesPerDay, defaultReviveCost: EconomyConfig.reviveBaseCost);
    });
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final r = await TriviaProgressService.instance.getRankLevel();
    if (mounted) setState(() => _rank = r);
  }

  /// Starting a mind game uses one heart. With none left, point to the way to earn more.
  Future<void> _play(Widget screen) async {
    final settings = context.read<SettingsService>();
    await settings.ensureTriviaLivesForToday(
        defaultLives: EconomyConfig.livesPerDay, defaultReviveCost: EconomyConfig.reviveBaseCost);
    if (!mounted) return;
    if (!await settings.spendHeart(EconomyConfig.heartCostToPlay)) {
      if (!mounted) return;
      final colors = AppColors.of(settings.theme);
      final game = GamificationService.instance;
      final cost = EconomyConfig.heartCoinCost;
      // With nothing waiting to be sorted, "sort to earn" leads nowhere, so offer the honest routes.
      // If the look-up fails for any reason, fall back to the plain prompt rather than show nothing.
      // The database answer is exact (it knows about the cooldown); if it is slow or fails, use the
      // thoughts already loaded in memory so the prompt always appears.
      final provider = context.read<ThoughtProvider>();
      bool nothingToSort;
      try {
        nothingToSort = (await SortGameService.instance.pickBatch(size: 1).timeout(const Duration(seconds: 2))).isEmpty;
      } catch (_) {
        nothingToSort = provider.unsortedThoughts.isEmpty;
      }
      if (!mounted) return;
      final bonusTaken = settings.thoughtBonusDay == bonusDayString(DateTime.now());
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: colors.card,
          title: Row(children: [
            Icon(Icons.heart_broken, color: colors.bad),
            const SizedBox(width: 10),
            Text('Out of hearts', style: appFont(color: colors.text, fontWeight: FontWeight.w800, fontSize: 18)),
          ]),
          content: Text(
            nothingToSort
                ? 'Every game uses hearts. You have no thoughts waiting to be sorted, so here are the ways to earn: finish tasks in Quick wins (half to a whole heart), '
                    '${bonusTaken ? 'and add a thought tomorrow (+${ThoughtBonusRules.dailyCoins} coins and half a heart, more every 7th day in a row)' : 'or add a thought today (+${ThoughtBonusRules.dailyCoins} coins and half a heart, more every 7th day in a row)'}. '
                    'Or spend $cost coins. A fresh set of hearts arrives tomorrow.\nYou have ${game.coinBalance} coins.'
                : 'Every game uses hearts. Spend $cost coins (earned in any game) to play now, or sort ${EconomyConfig.sortedPerHeart} ideas to earn a heart. A fresh set arrives tomorrow.\nYou have ${game.coinBalance} coins.',
            style: appFont(color: colors.mute, fontSize: 14, height: 1.4),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, 'no'), child: const Text('Not now')),
            if (nothingToSort) ...[
              OutlinedButton(onPressed: () => Navigator.pop(ctx, 'sprint'), child: const Text('Quick wins')),
              if (!bonusTaken) OutlinedButton(onPressed: () => Navigator.pop(ctx, 'add'), child: const Text('Add a thought')),
            ] else
              OutlinedButton(onPressed: () => Navigator.pop(ctx, 'sort'), child: const Text('Sort to earn')),
            FilledButton(
              onPressed: game.coinBalance >= cost ? () => Navigator.pop(ctx, 'coins') : null,
              child: Text('Use $cost coins'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (choice == 'sort') {
        await _open(const SortGameScreen());
      } else if (choice == 'sprint') {
        await _open(const TaskSprintScreen());
      } else if (choice == 'add') {
        context.read<NavigationNotifier>().goToCapture();
      } else if (choice == 'coins') {
        final paid = await game.spendCoins(cost, 'heart_purchase',
            refId: 'heart:${DateTime.now().millisecondsSinceEpoch}');
        if (!mounted) return;
        if (paid) await _open(screen); // the coins paid for this play
      }
      return;
    }
    if (!mounted) return;
    await _open(screen);
  }

  /// Today's game costs no heart to start: hearts are lives, spent when you lose. With none left you are done.
  Future<void> _playToday(Widget screen) async {
    final settings = context.read<SettingsService>();
    await settings.ensureTriviaLivesForToday(
        defaultLives: EconomyConfig.livesPerDay, defaultReviveCost: EconomyConfig.reviveBaseCost);
    if (!mounted) return;
    if (settings.hearts <= 0 && !await offerRevive(context, settings)) return;
    if (!mounted) return;
    await _open(screen);
  }

  _TodayMeta _metaFor(DailyGame g) {
    switch (g) {
      case DailyGame.trivia:
        return _TodayMeta('trivia', 'Trivia', 'Answer questions, rank up and earn rewards.', Icons.quiz_rounded, const TriviaScreen());
      case DailyGame.wordSprint:
        return _quiz(QuizGames.wordSprint, 'word_sprint', 'Word Sprint', 'Learn the meaning');
      case DailyGame.spellCheck:
        return _quiz(QuizGames.spellCheck, 'spell_check', 'Spell Check', 'Spot the right spelling');
      case DailyGame.unscramble:
        return _quiz(QuizGames.unscramble, 'unscramble', 'Unscramble', 'Find the hidden word');
      case DailyGame.quickMath:
        return _quiz(QuizGames.quickMath, 'quick_math', 'Quick Math', '60 seconds, as many as you can');
      case DailyGame.numberSeries:
        return _quiz(QuizGames.numberSeries, 'number_series', 'Number Series', 'What comes next?');
      case DailyGame.walkInTheirShoes:
        return _quiz(QuizGames.walkInTheirShoes, 'empathy', 'Walk in Their Shoes', 'See it from their side');
      case DailyGame.blockStack:
        return _TodayMeta('block_stack', 'Block Stack', 'Fit falling blocks', Icons.view_module_rounded, const BlockStackGame());
      case DailyGame.laneRacer:
        return _TodayMeta('lane_racer', 'Lane Racer', 'Dodge the traffic', Icons.directions_car_filled_rounded, const LaneRacerGame());
    }
  }

  _TodayMeta _quiz(QuizConfig c, String id, String title, String subtitle) =>
      _TodayMeta(id, title, subtitle, c.icon, QuizGameScreen(config: c));

  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) _load();
  }

  /// One column on phones, two on wide windows.
  Widget _grid(List<Widget> items) => LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < 560) {
          return Column(children: [
            for (final w in items) Padding(padding: const EdgeInsets.only(bottom: 10), child: w),
          ]);
        }
        return Column(children: [
          for (var i = 0; i < items.length; i += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(child: items[i]),
                  const SizedBox(width: 10),
                  Expanded(child: i + 1 < items.length ? items[i + 1] : const SizedBox()),
                ]),
              ),
            ),
        ]);
      });

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final game =context.watch<GamificationService>();
    final colors = AppColors.of(settings.theme);
    final reduce = settings.reduceAnimations;
    if (reduce) {
      _pulse.stop();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
    final todaySorted = settings.sortGameSortedToday();
    final lives = settings.hearts;
    final today = _metaFor(dailyGameFor(DateTime.now()));

    Widget tile(IconData icon, String title, String subtitle, Color tint, Widget screen, {String? status, bool costsHeart = false}) =>
        _GameTile(
          colors: colors,
          icon: icon,
          title: title,
          subtitle: subtitle,
          status: status,
          tint: tint,
          reduce: reduce,
          onTap: () => costsHeart ? _play(screen) : _open(screen),
        );

    String bestOf(String id) {
      final lv = settings.gameLevel(id);
      final best = settings.gameBest(id) > 0 ? 'Best ${settings.gameBest(id)}' : 'Not played yet';
      return lv > 1 ? 'Level $lv  •  $best' : best;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Games')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 28), children: [
              // 1. Today's game: one game a day, hearts are your lives.
              _HeroCard(
                colors: colors,
                pulse: _pulse,
                reduce: reduce,
                icon: today.icon,
                tag: lives > 0 ? 'Today\'s game' : 'Done for today',
                title: today.title,
                subtitle: today.subtitle,
                status: today.id == 'trivia'
                    ? 'Hearts $lives/${EconomyConfig.livesPerDay}  •  Rank L$_rank  •  ${TriviaProgressService.instance.tierTitleForLevel(_rank)}'
                    : 'Hearts $lives/${EconomyConfig.livesPerDay}  •  ${bestOf(today.id)}',
                onTap: () => _playToday(today.screen),
              ),
              const SizedBox(height: 12),
              _statsRow(colors, game, lives),
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 4, right: 4),
                child: Text(
                  'Every day brings one game. Play as many levels as you like, but each time you lose it costs a heart. '
                  'With no hearts left you are done for the day. You can pay coins for up to ${EconomyConfig.revivesPerDay} revives a day. Tomorrow is a different game.',
                  style: appFont(color: colors.mute, fontSize: 12, height: 1.35),
                ),
              ),
              LevelStrip(colors: colors),

              // 2. Earning: not games. They pay coins (for revives) and hearts.
              SectionTitle('Earn coins and hearts', colors: colors, trailing: 'Not games, just useful'),
              _grid([
                tile(Icons.swap_vert_circle_outlined, 'Tidy up', 'Sort loose thoughts into buckets. Unlimited, and it pays coins.', colors.gold,
                    const SortGameScreen(),
                    status: '$todaySorted sorted today  •  +${EconomyConfig.sortBatchReward} coins per ${EconomyConfig.sortBatchSize}'),
                tile(Icons.bolt_rounded, 'Quick wins', 'Pick real tasks, finish them, level up', const Color(0xFF66BB6A),
                    const TaskSprintScreen(),
                    status: settings.gameLevel('task_sprint') > 1 ? 'Level ${settings.gameLevel('task_sprint')}' : 'Free, no heart needed'),
              ]),

              // 3. The rest, folded away. They are not in the daily rotation yet.
              Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(horizontal: 4),
                  title: Text('More games', style: appFont(color: colors.text, fontSize: 16, fontWeight: FontWeight.w800)),
                  subtitle: Text('Not in the daily rotation yet. 1 heart each', style: appFont(color: colors.mute, fontSize: 12)),
                  children: [
              SectionTitle('Mind games', colors: colors, trailing: '1 heart each'),
              _grid([
                  tile(Icons.grid_view_rounded, 'Memory Match', 'Find the pairs', const Color(0xFF26A69A),
                      const MemoryMatchScreen(),
                      status: bestOf('memory_6'), costsHeart: true),
                  tile(Icons.graphic_eq, 'Pattern Echo', 'Repeat the lights', const Color(0xFF42A5F5),
                      const PatternEchoScreen(),
                      status: bestOf('pattern_echo'), costsHeart: true),
              ]),

              SectionTitle('Focus and speed', colors: colors, trailing: 'Attention and reflexes'),
              _grid([
                tile(Icons.touch_app_rounded, 'Fast Fingers', 'Tap the light before it fades', const Color(0xFF26C6DA),
                    const FastFingersScreen(),
                    status: bestOf('fast_fingers'), costsHeart: true),
                tile(Icons.visibility_rounded, 'Odd Letter', 'Spot the lookalike', const Color(0xFF9CCC65),
                    const OddLetterScreen(),
                    status: bestOf('odd_letter'), costsHeart: true),
              ]),

              SectionTitle('Think like a coder', colors: colors, trailing: 'Algorithms for beginners'),
              _grid([
                tile(Icons.smart_toy_outlined, 'Algorithm Quest', 'Program a robot with steps and loops',
                    const Color(0xFF26A69A), const AlgorithmQuestScreen(),
                    status: settings.gameBest('algorithm_quest') > 0
                        ? 'Level ${settings.gameBest('algorithm_quest')} of $algorithmLevelCount cleared'
                        : 'Not played yet',
                    costsHeart: true),
                tile(Icons.precision_manufacturing_rounded, 'Robot Missions', '111 jobs: carry, sort, push, build. Blocks, Python or C',
                    const Color(0xFF42A5F5), const ArenaScreen(),
                    status: settings.arenaClearedCount > 0
                        ? '${settings.arenaClearedCount} of $arenaLevelCount cleared'
                        : 'New  •  111 levels',
                    costsHeart: true),
                tile(Icons.account_tree_rounded, 'Process Lab', 'Describe a process, see it, tweak it',
                    const Color(0xFFFF8A65), const ProcessLabScreen(),
                    status: settings.gameLevel('process_lab') > 1 ? 'Level ${settings.gameLevel('process_lab')}  •  AI helps' : 'New  •  AI helps',
                    costsHeart: true),
              ]),

                  ],
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _statsRow(AppColors colors, GamificationService game, int hearts) {
    return GameCard(
      colors: colors,
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Coins ${game.coinBalance}  •  Lv ${game.level}  •  Streak ${game.streak}',
                style: appFont(color: colors.text, fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 6),
            Row(children: [
              HeartsRow(
                  lives: hearts,
                  max: hearts > EconomyConfig.livesPerDay ? hearts : EconomyConfig.livesPerDay,
                  half: context.read<SettingsService>().hasHalfHeart,
                  colors: colors),
              const SizedBox(width: 8),
              Flexible(
                child: Text('Hearts for all games. Sort, finish tasks or add a thought to earn more.',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: appFont(color: colors.mute, fontSize: 11)),
              ),
            ]),
          ]),
        ),
        TextButton(onPressed: () => _open(const ProfileScreen()), child: const Text('Profile')),
      ]),
    );
  }
}

/// What the Games tab needs to show and open today's game.
class _TodayMeta {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Widget screen;
  const _TodayMeta(this.id, this.title, this.subtitle, this.icon, this.screen);
}

/// The big card at the top. It breathes (a soft glow) so the eye goes here first.
class _HeroCard extends StatefulWidget {
  final AppColors colors;
  final Animation<double> pulse;
  final bool reduce;
  final IconData icon;
  final String tag;
  final String title;
  final String subtitle;
  final String status;
  final VoidCallback onTap;
  const _HeroCard({
    required this.colors,
    required this.pulse,
    required this.reduce,
    required this.icon,
    required this.tag,
    required this.title,
    required this.subtitle,
    required this.status,
    required this.onTap,
  });

  @override
  State<_HeroCard> createState() => _HeroCardState();
}

class _HeroCardState extends State<_HeroCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    return AnimatedBuilder(
      animation: widget.pulse,
      builder: (context, _) {
        final glow = widget.reduce ? .25 : .18 + .22 * widget.pulse.value;
        return MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: AnimatedScale(
            scale: _hover && !widget.reduce ? 1.015 : 1,
            duration: const Duration(milliseconds: 140),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: widget.onTap,
                child: Ink(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [c.gold.withValues(alpha: .38), c.card],
                    ),
                    border: Border.all(color: c.gold, width: _hover ? 3 : 2),
                    boxShadow: [BoxShadow(color: c.gold.withValues(alpha: glow), blurRadius: 30, spreadRadius: 1)],
                  ),
                  child: Row(children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(color: c.gold, shape: BoxShape.circle),
                      child: Icon(widget.icon, size: 40, color: Colors.black),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Tag(widget.tag, color: c.gold),
                        const SizedBox(height: 6),
                        Text(widget.title, style: appFont(color: c.text, fontSize: 26, fontWeight: FontWeight.w800, height: 1.1)),
                        const SizedBox(height: 4),
                        Text(widget.subtitle, style: appFont(color: c.mute, fontSize: 14, height: 1.3)),
                        const SizedBox(height: 8),
                        Text(widget.status, style: appFont(color: c.gold, fontSize: 12, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                    Icon(Icons.play_circle_fill_rounded, color: c.gold, size: 40),
                  ]),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A game card that lights up under the mouse and when reached with the keyboard.
/// Hover = gold outline; focused/pressed = stronger glow, so the current one stands out.
class _GameTile extends StatefulWidget {
  final AppColors colors;
  final IconData icon;
  final String title;
  final String subtitle;
  final String? status;
  final Color tint;
  final bool reduce;
  final VoidCallback onTap;
  const _GameTile({
    required this.colors,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.tint,
    required this.reduce,
    required this.onTap,
    this.status,
  });

  @override
  State<_GameTile> createState() => _GameTileState();
}

class _GameTileState extends State<_GameTile> {
  bool _hover = false;
  bool _focus = false;
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    final lit = _hover || _focus;
    final border = _focus ? c.gold : (_hover ? widget.tint : c.line);
    return FocusableActionDetector(
      mouseCursor: SystemMouseCursors.click,
      onShowHoverHighlight: (v) => setState(() => _hover = v),
      onShowFocusHighlight: (v) => setState(() => _focus = v),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
          widget.onTap();
          return null;
        }),
      },
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: widget.reduce ? 1 : (_down ? .98 : (lit ? 1.02 : 1)),
          duration: const Duration(milliseconds: 130),
          child: AnimatedContainer(
            duration: Duration(milliseconds: widget.reduce ? 0 : 150),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: lit ? Color.alphaBlend(widget.tint.withValues(alpha: .10), c.card) : c.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: border, width: lit ? 2.5 : 1),
              boxShadow: lit ? [BoxShadow(color: widget.tint.withValues(alpha: .35), blurRadius: 18)] : null,
            ),
            child: Row(children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: widget.tint.withValues(alpha: .18), borderRadius: BorderRadius.circular(14)),
                child: Icon(widget.icon, color: widget.tint, size: 30),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(widget.title, style: appFont(color: c.text, fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(widget.subtitle, style: appFont(color: c.mute, fontSize: 13)),
                  if (widget.status != null) ...[
                    const SizedBox(height: 4),
                    Text(widget.status!, style: appFont(color: widget.tint, fontSize: 12, fontWeight: FontWeight.w700)),
                  ],
                ]),
              ),
              Icon(Icons.chevron_right, color: lit ? widget.tint : c.mute),
            ]),
          ),
        ),
      ),
    );
  }
}
