import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app_theme.dart';
import '../services/achievement_service.dart';
import '../services/daily_quests.dart';
import 'game_widgets.dart';
import 'package:provider/provider.dart';
import '../database_helper.dart';
import '../models/trivia_question.dart';
import '../services/economy_config.dart';
import '../services/gamification_service.dart';
import '../services/trivia_progress_service.dart';
import '../settings_service.dart';
import '../utils/app_logger.dart';
import 'daily_game.dart';
import 'sort_game_screen.dart';
import 'trivia_repository.dart';

class TriviaScreen extends StatefulWidget {
  const TriviaScreen({super.key});
  @override
  State<TriviaScreen> createState() => _TriviaScreenState();
}

class _TriviaScreenState extends State<TriviaScreen> {
  int rankLevel = 1;
  int qIndex = 0;
  int lives = EconomyConfig.livesPerDay;
  int reviveCost = EconomyConfig.reviveBaseCost;
  int correctInLevel = 0;
  bool _answeredCurrent = false;
  int? _picked; // option tapped for the current question (drives the reveal colours)
  List<TriviaQuestion> questions = [];
  bool loading = true;
  String? message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    final settings = context.read<SettingsService>();
    await settings.ensureTriviaLivesForToday(defaultLives: EconomyConfig.livesPerDay, defaultReviveCost: EconomyConfig.reviveBaseCost);
    rankLevel = await TriviaProgressService.instance.getRankLevel();
    lives = settings.triviaLivesRemaining;
    reviveCost = ReviveRules.costFor(settings.revivesUsedToday) ?? EconomyConfig.reviveCostCap;
    questions = await TriviaRepository.questionsForLevel(rankLevel);
    qIndex = 0;
    correctInLevel = 0;
    _answeredCurrent = false;
    if (mounted) setState(() => loading = false);
  }

  Future<void> _reportQuestion(TriviaQuestion q) async {
    try {
      final db = await DatabaseHelper.instance.database;
      await db.insert('question_reports', {
        'id': 'qr_${q.id}_${DateTime.now().millisecondsSinceEpoch}',
        'question_id': q.id,
        'reason': 'user_report',
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Question reported. Thanks.')));
    } catch (e, st) {
      AppLogger.error('Trivia', 'Report question failed: $e', st);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e')));
    }
  }

  Future<void> _answer(int i) async {
    if (qIndex >= questions.length || _answeredCurrent) return;
    _answeredCurrent = true;
    final q = questions[qIndex];
    final correct = i == q.correctIndex;
    final settingsRef = context.read<SettingsService>();
    setState(() => _picked = i);
    await TriviaProgressService.instance.recordQuestionResult(correct: correct);
    if (correct) {
      correctInLevel++;
      final diff = _difficultyLevel(q.difficulty);
      final award = await GamificationService.instance.awardTriviaAnswer(difficulty: diff, questionId: q.id);
      message = 'Correct! +${award.xp} XP, +${award.coins} coins';
      if (q.difficulty.toLowerCase() == 'hard') await AchievementService.instance.bump('expert_correct');
      await AchievementService.instance.refresh();
    } else {
      lives--;
      await settingsRef.setTriviaLivesRemaining(lives);
      message = 'Not quite - the answer was "${q.options[q.correctIndex]}".';
    }
    if (mounted) setState(() {});
    final reduce = settingsRef.reduceAnimations;
    await Future.delayed(Duration(milliseconds: reduce ? 500 : (correct ? 900 : 1500)));
    if (!mounted) return;
    _picked = null;
    if (lives <= 0) {
      // Out of lives: stay on this question so it can be retried after a revive.
      if (mounted) setState(() {});
      return;
    }
    qIndex++;
    await TriviaProgressService.instance.setLevelProgress(qIndex.clamp(0, EconomyConfig.triviaQuestionsPerRankLevel - 1));

    if (qIndex >= questions.length) {
      final perfect = correctInLevel == questions.length;
      final levelResult = await GamificationService.instance.awardTriviaLevelCompletion(rankLevel: rankLevel, perfect: perfect);
      final rank = await TriviaProgressService.instance.completeRankLevel(perfect: perfect);
      if (!mounted) return;
      final tierUp = rank['tierUp'] == true;
      await showDialog(context: context, builder: (ctx) => AlertDialog(
        title: Text(tierUp ? 'Tier up!' : 'Level complete'),
        content: Text('Score $correctInLevel/${questions.length}\n+${levelResult.coins} coins, +${levelResult.xp} XP\n${tierUp ? "New tier unlocked!" : "Next level ready."}'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Next level'))],
      ));
      await AchievementService.instance.bump(DailyQuests.triviaKey());
      await AchievementService.instance.refresh();
      await _load();
      return;
    }
    _answeredCurrent = false;
    if (mounted) setState(() {});
  }

  int _difficultyLevel(String d) {
    switch (d.toLowerCase()) {
      case 'easy': return 1;
      case 'medium': return 3;
      case 'hard': return 5;
      default: return 2;
    }
  }

  Future<void> _revive() async {
    final settings = context.read<SettingsService>();
    // Two paid revives a day, then you are done until tomorrow.
    if (ReviveRules.costFor(settings.revivesUsedToday) == null) {
      setState(() => message = 'No revives left today');
      return;
    }
    final ok = await GamificationService.instance.spendCoins(reviveCost, 'trivia_revive', refId: 'revive:$rankLevel:${DateTime.now().millisecondsSinceEpoch}');
    if (!ok) { setState(() => message = 'Not enough coins'); return; }
    lives = 1;
    _answeredCurrent = false;
    _picked = null;
    await settings.recordRevive();
    reviveCost = ReviveRules.costFor(settings.revivesUsedToday) ?? reviveCost;
    await settings.setTriviaLivesRemaining(lives);
    setState(() => message = 'Revived!');
  }

  void _showCredits() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Question credits'),
        content: const Text(
          'Many questions come from the Open Trivia Database (opentdb.com), '
          'licensed under CC BY-SA 4.0 (creativecommons.org/licenses/by-sa/4.0/). '
          'Questions are used as-is; additions made by ThoughtHolder are shared under the same licence.',
        ),
        actions: [
          TextButton(
            onPressed: () => launchUrl(Uri.parse('https://opentdb.com/')),
            child: const Text('Open opentdb.com'),
          ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final colors = AppColors.of(settings.theme);
    if (loading) {
      return Scaffold(backgroundColor: colors.bg, body: const Center(child: CircularProgressIndicator()));
    }
    final game = context.watch<GamificationService>();
    final dead = lives <= 0;
    final q = questions.isEmpty ? null : questions[qIndex.clamp(0, questions.length - 1)];
    final missing = (reviveCost - game.coinBalance).clamp(0, 1 << 30);
    final title = TriviaProgressService.instance.tierTitleForLevel(rankLevel);
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.bg,
        elevation: 0,
        title: const Text('Trivia'),
        actions: [
          IconButton(tooltip: 'Question credits', icon: const Icon(Icons.info_outline), onPressed: _showCredits),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: q == null
                ? Center(child: Text('No questions available', style: appFont(color: colors.mute)))
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                    children: [
                      _header(colors, title),
                      const SizedBox(height: 14),
                      _tags(colors, q),
                      const SizedBox(height: 12),
                      GameCard(
                        colors: colors,
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                        child: Text(q.question,
                            style: appFont(color: colors.text, fontSize: 20, fontWeight: FontWeight.w700, height: 1.35)),
                      ),
                      const SizedBox(height: 14),
                      for (int i = 0; i < q.options.length; i++) _option(colors, q, i, dead),
                      if (message != null && !dead)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Center(
                            child: Text(message!,
                                textAlign: TextAlign.center,
                                style: appFont(
                                    color: message!.startsWith('Correct') ? colors.ok : colors.mute,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ),
                      if (dead) _deadEnd(colors, game.coinBalance, missing),
                      const SizedBox(height: 8),
                      Center(
                        child: TextButton.icon(
                          onPressed: () => _reportQuestion(q),
                          icon: Icon(Icons.flag_outlined, size: 16, color: colors.mute),
                          label: Text('Report this question', style: appFont(color: colors.mute, fontSize: 12)),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _header(AppColors colors, String title) {
    return GameCard(
      colors: colors,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: colors.goldBg, borderRadius: BorderRadius.circular(10)),
            child: Text('L$rankLevel', style: appFont(color: colors.gold, fontSize: 15, fontWeight: FontWeight.w800, height: 1)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(title, style: appFont(color: colors.text, fontSize: 16, fontWeight: FontWeight.w700))),
          HeartsRow(lives: lives, max: EconomyConfig.livesPerDay, colors: colors),
        ]),
        const SizedBox(height: 14),
        SegmentedProgress(total: questions.length, done: qIndex, colors: colors),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: Text('Question ${(qIndex + 1).clamp(1, questions.length)} of ${questions.length}',
              style: appFont(color: colors.mute, fontSize: 12)),
        ),
      ]),
    );
  }

  Widget _tags(AppColors colors, TriviaQuestion q) {
    final d = q.difficulty.toLowerCase();
    final dc = tierColor(d == 'easy' || d == 'medium' || d == 'hard' ? d : 'medium', colors);
    final lvl = _difficultyLevel(q.difficulty);
    final coins = EconomyConfig.triviaCoinsByDifficulty[lvl];
    final xp = EconomyConfig.triviaXpByDifficulty[lvl];
    return Wrap(spacing: 8, runSpacing: 6, children: [
      Tag(q.category.replaceFirst('Entertainment: ', '').replaceFirst('Science: ', ''), color: colors.mute),
      Tag(d.isEmpty ? 'medium' : d, color: dc),
      Tag(coins > 0 ? '+$xp XP  +$coins coins' : '+$xp XP', color: colors.gold),
    ]);
  }

  Widget _option(AppColors colors, TriviaQuestion q, int i, bool dead) {
    final revealed = _picked != null;
    final isPicked = _picked == i;
    final isAnswer = i == q.correctIndex;
    Color border = colors.line;
    Color fill = colors.card;
    Color letterBg = colors.line;
    Color letterFg = colors.mute;
    IconData? trailing;
    if (revealed) {
      if (isAnswer) {
        border = colors.ok;
        fill = colors.ok.withValues(alpha: .14);
        letterBg = colors.ok;
        letterFg = colors.bg;
        trailing = Icons.check_circle;
      } else if (isPicked) {
        border = colors.bad;
        fill = colors.bad.withValues(alpha: .14);
        letterBg = colors.bad;
        letterFg = colors.bg;
        trailing = Icons.cancel;
      }
    }
    final dim = revealed && !isAnswer && !isPicked;
    final tint = trailing == Icons.check_circle ? colors.ok : colors.bad;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Opacity(
        opacity: dim ? .45 : 1,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: (dead || revealed || _answeredCurrent) ? null : () => _answer(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: border, width: revealed && (isAnswer || isPicked) ? 2 : 1),
              ),
              child: Row(children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: letterBg, shape: BoxShape.circle),
                  child: Text(String.fromCharCode(65 + i),
                      style: appFont(color: letterFg, fontSize: 13, fontWeight: FontWeight.w800, height: 1)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(q.options[i],
                      style: appFont(color: colors.text, fontSize: 16, fontWeight: FontWeight.w600, height: 1.25)),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 8),
                  Icon(trailing, color: tint, size: 22),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _deadEnd(AppColors colors, int balance, int missing) {
    final nextReset = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day).add(const Duration(days: 1));
    final hh = nextReset.hour.toString().padLeft(2, '0');
    final mm = nextReset.minute.toString().padLeft(2, '0');
    final revivesLeft = ReviveRules.costFor(context.read<SettingsService>().revivesUsedToday) != null;
    final canRevive = revivesLeft && missing == 0;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: GameCard(
        colors: colors,
        accent: colors.bad,
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.heart_broken, color: colors.bad, size: 28),
            const SizedBox(width: 10),
            Text('Out of lives', style: appFont(color: colors.text, fontSize: 18, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: StatPill(colors: colors, icon: Icons.monetization_on, value: '$balance', label: 'Your coins')),
            const SizedBox(width: 10),
            Expanded(
              child: StatPill(
                colors: colors,
                icon: Icons.favorite,
                value: '$reviveCost',
                label: !revivesLeft ? 'No revives left' : (canRevive ? 'Revive cost' : '$missing short'),
                tint: colors.bad,
              ),
            ),
          ]),
          const SizedBox(height: 12),
          Text(
            revivesLeft
                ? 'You can revive up to ${ReviveRules.perDay} times a day, and the second costs more. Fresh hearts return at $hh:$mm local time.'
                : 'You are done with Trivia for today. Fresh hearts return at $hh:$mm local time.',
            style: appFont(color: colors.mute, fontSize: 12, height: 1.35),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: canRevive ? _revive : null,
                icon: const Icon(Icons.favorite, size: 18),
                label: Text('Revive  ($reviveCost)'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SortGameScreen())),
                icon: const Icon(Icons.swap_vert_circle_outlined, size: 18),
                label: const Text('Sort to earn hearts'),
              ),
            ),
          ]),
          if (message != null && message!.startsWith('Not enough'))
            Padding(padding: const EdgeInsets.only(top: 8), child: Text(message!, style: appFont(color: colors.bad, fontSize: 12))),
        ]),
      ),
    );
  }
}
