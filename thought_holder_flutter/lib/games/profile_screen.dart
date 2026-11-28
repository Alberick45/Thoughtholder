import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../database_helper.dart';
import '../services/achievement_config.dart';
import '../services/achievement_service.dart';
import '../services/gamification_service.dart';
import '../services/trivia_progress_service.dart';
import '../settings_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic> trivia = {};
  List<Map<String, dynamic>> ledger = [];
  Map<String, int> achProgress = {};
  Set<String> unlocked = {};
  bool loading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final t = await TriviaProgressService.instance.getState();
    final db = await DatabaseHelper.instance.database;
    final l = await db.query('coin_ledger', orderBy: 'created_at DESC', limit: 20);
    final p = await AchievementService.instance.getProgressMap();
    final u = await AchievementService.instance.getUnlockedIds();
    if (!mounted) return;
    setState(() { trivia = t; ledger = l; achProgress = p; unlocked = u; loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final game = context.watch<GamificationService>();
    final colors = AppColors.of(settings.theme);
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final rank = (trivia['rankLevel'] as int?) ?? 1;
    final total = (trivia['totalAnswered'] as int?) ?? 0;
    final correct = (trivia['totalCorrect'] as int?) ?? 0;
    final acc = total == 0 ? 0 : ((correct * 100) / total).round();
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        _card(colors, 'Progress', [
          'Main Level ${game.level} (${game.currentLevelXp}/${game.nextLevelTargetXp} XP)',
          'Coins: ${game.coinBalance}',
          'Streak: ${game.streak} (best in meta not tracked separately)',
          'Trivia Rank: L$rank ${TriviaProgressService.instance.tierTitleForLevel(rank)}',
          'Trivia answered: $total, correct: $correct, accuracy: $acc%',
          'Best answer streak: ${trivia['bestStreak'] ?? 0}',
        ]),
        const SizedBox(height: 12),
        Text('Achievements', style: appFont(color: colors.text, fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: AchievementConfig.all.map((a) {
          final isUnlocked = unlocked.contains(a.id);
          final p = (achProgress[a.id] ?? 0).clamp(0, a.target);
          final hiddenLocked = a.hidden && !isUnlocked;
          return Container(width: 160, padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: colors.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: colors.line)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(hiddenLocked ? '???' : a.name, style: appFont(color: colors.text, fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 4),
            Text(hiddenLocked ? 'Hidden achievement' : a.description, style: appFont(color: colors.mute, fontSize: 11)),
            const SizedBox(height: 6),
            LinearProgressIndicator(value: a.target == 0 ? 0 : p / a.target),
            const SizedBox(height: 4),
            Text(isUnlocked ? 'Unlocked' : '$p/${a.target} • +${a.coinReward}c', style: appFont(color: colors.gold, fontSize: 11)),
          ]));
        }).toList()),
        const SizedBox(height: 12),
        Text('Recent coin history', style: appFont(color: colors.text, fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 8),
        ...ledger.map((r) {
          final delta = (r['delta'] as num?)?.toInt() ?? 0;
          return ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text('${delta >= 0 ? '+' : ''}$delta • ${r['reason']}', style: appFont(color: colors.text, fontSize: 13)),
            subtitle: Text('${r['ref_id'] ?? r['idempotency_key'] ?? ''}', style: appFont(color: colors.mute, fontSize: 11)),
          );
        }),
      ]),
    );
  }

  Widget _card(AppColors colors, String title, List<String> lines) {
    return Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: colors.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: colors.line)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: appFont(color: colors.text, fontWeight: FontWeight.bold)), const SizedBox(height: 8), ...lines.map((l)=>Padding(padding: const EdgeInsets.only(bottom:4), child: Text(l, style: appFont(color: colors.mute, fontSize: 13))))]));
  }
}
