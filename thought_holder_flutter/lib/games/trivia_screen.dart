import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/achievement_service.dart';
import 'package:provider/provider.dart';
import '../database_helper.dart';
import '../models/trivia_question.dart';
import '../services/economy_config.dart';
import '../services/gamification_service.dart';
import '../services/trivia_progress_service.dart';
import '../settings_service.dart';
import '../utils/app_logger.dart';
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
    reviveCost = settings.triviaReviveCost;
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
      await context.read<SettingsService>().setTriviaLivesRemaining(lives);
      message = 'Wrong - life lost.';
    }
    qIndex++;
    await TriviaProgressService.instance.setLevelProgress(qIndex.clamp(0, EconomyConfig.triviaQuestionsPerRankLevel - 1));

    if (lives <= 0) {
      if (mounted) setState(() {});
      return;
    }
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
    final ok = await GamificationService.instance.spendCoins(reviveCost, 'trivia_revive', refId: 'revive:$rankLevel:${DateTime.now().millisecondsSinceEpoch}');
    if (!ok) { setState(() => message = 'Not enough coins'); return; }
    lives = 1;
    reviveCost = (reviveCost * EconomyConfig.reviveMultiplier).clamp(EconomyConfig.reviveBaseCost, EconomyConfig.reviveCostCap).toInt();
    await settings.setTriviaLivesRemaining(lives);
    await settings.setTriviaReviveCost(reviveCost);
    setState(() => message = 'Revived!');
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final dead = lives <= 0;
    final q = questions.isEmpty ? null : questions[qIndex.clamp(0, questions.length - 1)];
    context.watch<SettingsService>();
    final missing = (reviveCost - context.watch<GamificationService>().coinBalance).clamp(0, 1 << 30);
    final nextReset = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day).add(const Duration(days: 1));
    return Scaffold(
      appBar: AppBar(
        title: Text('Trivia L$rankLevel'),
        actions: [
          IconButton(
            tooltip: 'Question credits',
            icon: const Icon(Icons.info_outline),
            onPressed: () => showDialog<void>(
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
            ),
          ),
        ],
      ),
      body: SafeArea(child: Padding(padding: const EdgeInsets.all(16), child: q == null ? const Center(child: Text('No questions available')) : ListView(children: [
        Text('Lives: $lives  •  Q ${(qIndex + 1).clamp(1, questions.length)}/${questions.length}'),
        const SizedBox(height: 12),
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Text(q.question, style: const TextStyle(fontSize: 18)))),
        const SizedBox(height: 12),
        for (int i = 0; i < q.options.length; i++)
          Padding(padding: const EdgeInsets.only(bottom: 8), child: ElevatedButton(onPressed: dead ? null : () => _answer(i), child: Text(q.options[i]))),
        TextButton.icon(onPressed: () => _reportQuestion(q), icon: const Icon(Icons.flag_outlined), label: const Text('Report this question')),
        if (dead) Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Out of lives. Revive cost: $reviveCost coins. Balance: ${context.watch<GamificationService>().coinBalance}. Missing: $missing.'),
          const SizedBox(height: 6),
          Text('Revive cost increases each revive and resets tomorrow.', style: const TextStyle(fontSize: 12)),
          Text('Next free lives: ${nextReset.hour.toString().padLeft(2,'0')}:${nextReset.minute.toString().padLeft(2,'0')} local time.', style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            ElevatedButton(onPressed: _revive, child: Text('Revive ($reviveCost)')),
            OutlinedButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SortGameScreen())), child: const Text('Earn coins')),
          ]),
        ]))),
        if (message != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(message!)),
      ]))),
    );
  }
}
