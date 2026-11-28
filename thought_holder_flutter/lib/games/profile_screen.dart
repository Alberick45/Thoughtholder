import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../database_helper.dart';
import '../services/achievement_config.dart';
import '../services/achievement_service.dart';
import '../services/economy_config.dart';
import '../services/gamification_service.dart';
import '../services/trivia_progress_service.dart';
import '../settings_service.dart';
import 'game_widgets.dart';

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
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final t = await TriviaProgressService.instance.getState();
    final db = await DatabaseHelper.instance.database;
    final l = await db.query('coin_ledger', orderBy: 'created_at DESC', limit: 15);
    final p = await AchievementService.instance.getProgressMap();
    final u = await AchievementService.instance.getUnlockedIds();
    if (!mounted) return;
    setState(() {
      trivia = t;
      ledger = l;
      achProgress = p;
      unlocked = u;
      loading = false;
    });
  }

  static const _reasonNames = {
    'daily_goal_complete': 'Daily goal',
    'level_up': 'Level up',
    'sort_game': 'Sort game',
    'trivia_answer': 'Trivia answers',
    'trivia_level': 'Trivia level',
    'trivia_revive': 'Revive',
    'achievement': 'Achievement',
  };

  String _reason(String r) {
    final known = _reasonNames[r];
    if (known != null) return known;
    final s = r.replaceAll('_', ' ').trim();
    return s.isEmpty ? 'Coins' : s[0].toUpperCase() + s.substring(1);
  }

  String _ago(int ms) {
    final d = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ms));
    if (d.inMinutes < 1) return 'just now';
    if (d.inHours < 1) return '${d.inMinutes}m ago';
    if (d.inDays < 1) return '${d.inHours}h ago';
    if (d.inDays < 7) return '${d.inDays}d ago';
    return '${(d.inDays / 7).floor()}w ago';
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final game = context.watch<GamificationService>();
    final colors = AppColors.of(settings.theme);
    if (loading) {
      return Scaffold(backgroundColor: colors.bg, body: const Center(child: CircularProgressIndicator()));
    }
    final done = AchievementConfig.all.where((a) => unlocked.contains(a.id)).length;
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(title: const Text('Profile'), backgroundColor: colors.bg, elevation: 0),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            _hero(colors, game),
            _triviaRank(colors),
            SectionTitle('Achievements', colors: colors, trailing: '$done / ${AchievementConfig.all.length}'),
            ..._achievementGroups(colors),
            SectionTitle('Recent coins', colors: colors),
            _ledger(colors),
          ],
        ),
      ),
    );
  }

  Widget _hero(AppColors colors, GamificationService game) {
    final need = math.max(1, game.nextLevelTargetXp);
    final frac = (game.currentLevelXp / need).clamp(0.0, 1.0);
    return GameCard(
      colors: colors,
      accent: colors.gold,
      padding: const EdgeInsets.all(20),
      child: Column(children: [
        Row(children: [
          SizedBox(
            width: 92,
            height: 92,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: frac,
                  strokeWidth: 7,
                  backgroundColor: colors.line,
                  valueColor: AlwaysStoppedAnimation(colors.gold),
                ),
              ),
              Column(mainAxisSize: MainAxisSize.min, children: [
                Text('LV', style: appFont(color: colors.mute, fontSize: 11, fontWeight: FontWeight.w700, height: 1)),
                Text('${game.level}', style: appFont(color: colors.text, fontSize: 32, fontWeight: FontWeight.w800, height: 1.05)),
              ]),
            ]),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Level ${game.level}', style: appFont(color: colors.text, fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text('${game.currentLevelXp} / ${game.nextLevelTargetXp} XP to next level',
                  style: appFont(color: colors.mute, fontSize: 13)),
              const SizedBox(height: 10),
              ThinBar(value: frac, color: colors.gold, colors: colors),
            ]),
          ),
        ]),
        const SizedBox(height: 18),
        Row(children: [
          Expanded(child: StatPill(colors: colors, icon: Icons.monetization_on, value: '${game.coinBalance}', label: 'Coins')),
          const SizedBox(width: 10),
          Expanded(
            child: StatPill(
              colors: colors,
              icon: Icons.local_fire_department,
              value: '${game.streak}',
              label: game.streak == 1 ? 'Day streak' : 'Day streak',
              tint: const Color(0xFFFF7043),
            ),
          ),
        ]),
      ]),
    );
  }

  Widget _triviaRank(AppColors colors) {
    final rank = (trivia['rankLevel'] as int?) ?? 1;
    final total = (trivia['totalAnswered'] as int?) ?? 0;
    final correct = (trivia['totalCorrect'] as int?) ?? 0;
    final best = (trivia['bestStreak'] as int?) ?? 0;
    final acc = total == 0 ? 0 : ((correct * 100) / total).round();
    final per = EconomyConfig.triviaLevelsPerTier;
    final inTier = (rank - 1) % per;
    final title = TriviaProgressService.instance.tierTitleForLevel(rank);
    final nextTitle = TriviaProgressService.instance.tierTitleForLevel(rank + per);
    const purple = Color(0xFFBA68C8);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: GameCard(
        colors: colors,
        accent: purple,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: purple.withValues(alpha: .18), shape: BoxShape.circle),
              child: const Icon(Icons.workspace_premium, color: purple, size: 26),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Trivia Rank', style: appFont(color: colors.mute, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1)),
                Text('$title  •  L$rank', style: appFont(color: colors.text, fontSize: 19, fontWeight: FontWeight.w800)),
              ]),
            ),
          ]),
          const SizedBox(height: 14),
          ThinBar(value: inTier / per, color: purple, colors: colors),
          const SizedBox(height: 6),
          Text(
            nextTitle == title
                ? 'Top tier reached'
                : '${per - inTier} level${per - inTier == 1 ? '' : 's'} to $nextTitle',
            style: appFont(color: colors.mute, fontSize: 12),
          ),
          const SizedBox(height: 14),
          Row(children: [
            _mini(colors, '$total', 'Answered'),
            _mini(colors, '$acc%', 'Accuracy'),
            _mini(colors, '$best', 'Best streak'),
          ]),
        ]),
      ),
    );
  }

  Widget _mini(AppColors colors, String v, String l) => Expanded(
        child: Column(children: [
          Text(v, style: appFont(color: colors.text, fontSize: 20, fontWeight: FontWeight.w800, height: 1.1)),
          const SizedBox(height: 2),
          Text(l, style: appFont(color: colors.mute, fontSize: 11, height: 1.1)),
        ]),
      );

  List<Widget> _achievementGroups(AppColors colors) {
    const order = ['easy', 'medium', 'hard', 'extreme'];
    const names = {'easy': 'Easy', 'medium': 'Medium', 'hard': 'Hard', 'extreme': 'Extreme'};
    final out = <Widget>[];
    for (final tier in order) {
      final defs = AchievementConfig.all.where((a) => a.tier == tier).toList();
      if (defs.isEmpty) continue;
      final c = tierColor(tier, colors);
      final got = defs.where((a) => unlocked.contains(a.id)).length;
      out.add(Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 8),
        child: Row(children: [
          Tag(names[tier]!, color: c),
          const SizedBox(width: 8),
          Text('$got/${defs.length}', style: appFont(color: colors.mute, fontSize: 12)),
        ]),
      ));
      out.add(LayoutBuilder(builder: (context, box) {
        final cols = box.maxWidth > 560 ? 3 : 2;
        final w = (box.maxWidth - 10 * (cols - 1)) / cols;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [for (final a in defs) SizedBox(width: w, child: _achievement(colors, a, c))],
        );
      }));
    }
    return out;
  }

  Widget _achievement(AppColors colors, AchievementDef a, Color c) {
    final isUnlocked = unlocked.contains(a.id);
    final p = (achProgress[a.id] ?? 0).clamp(0, a.target);
    final secret = a.hidden && !isUnlocked;
    return Opacity(
      opacity: isUnlocked ? 1 : (secret ? .6 : .9),
      child: GameCard(
        colors: colors,
        accent: isUnlocked ? c : null,
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: c.withValues(alpha: isUnlocked ? .22 : .1), shape: BoxShape.circle),
              child: Icon(
                isUnlocked ? Icons.emoji_events : (secret ? Icons.help_outline : Icons.lock_outline),
                color: isUnlocked ? c : colors.mute,
                size: 18,
              ),
            ),
            const Spacer(),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.monetization_on, size: 13, color: colors.gold),
              const SizedBox(width: 3),
              Text('${a.coinReward}', style: appFont(color: colors.gold, fontSize: 12, fontWeight: FontWeight.w800)),
            ]),
          ]),
          const SizedBox(height: 10),
          Text(secret ? 'Hidden achievement' : a.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: appFont(color: colors.text, fontSize: 14, fontWeight: FontWeight.w800, height: 1.2)),
          const SizedBox(height: 2),
          Text(secret ? 'Keep playing to find out.' : a.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: appFont(color: colors.mute, fontSize: 12, height: 1.25)),
          const SizedBox(height: 10),
          if (isUnlocked)
            Text('Unlocked', style: appFont(color: c, fontSize: 12, fontWeight: FontWeight.w800))
          else ...[
            ThinBar(value: a.target == 0 ? 0 : p / a.target, color: c, colors: colors, height: 5),
            const SizedBox(height: 4),
            Text(secret ? '???' : '$p / ${a.target}', style: appFont(color: colors.mute, fontSize: 11)),
          ],
        ]),
      ),
    );
  }

  Widget _ledger(AppColors colors) {
    if (ledger.isEmpty) {
      return GameCard(
        colors: colors,
        child: Text('No coin activity yet. Sort thoughts or play trivia to earn coins.',
            style: appFont(color: colors.mute, fontSize: 13)),
      );
    }
    return GameCard(
      colors: colors,
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(children: [
        for (var i = 0; i < ledger.length; i++) ...[
          _ledgerRow(colors, ledger[i]),
          if (i != ledger.length - 1) Divider(height: 1, indent: 60, color: colors.line),
        ],
      ]),
    );
  }

  Widget _ledgerRow(AppColors colors, Map<String, dynamic> r) {
    final delta = (r['delta'] as num?)?.toInt() ?? 0;
    final gain = delta >= 0;
    final c = gain ? colors.ok : colors.bad;
    final at = (r['created_at'] as num?)?.toInt();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(color: c.withValues(alpha: .15), shape: BoxShape.circle),
          child: Icon(gain ? Icons.arrow_upward : Icons.arrow_downward, size: 16, color: c),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_reason('${r['reason'] ?? ''}'), style: appFont(color: colors.text, fontSize: 14, fontWeight: FontWeight.w600, height: 1.2)),
            if (at != null) Text(_ago(at), style: appFont(color: colors.mute, fontSize: 11, height: 1.2)),
          ]),
        ),
        Text('${gain ? '+' : ''}$delta', style: appFont(color: c, fontSize: 15, fontWeight: FontWeight.w800)),
      ]),
    );
  }
}
