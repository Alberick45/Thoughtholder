import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../services/economy_config.dart';
import '../services/gamification_service.dart';
import '../services/trivia_progress_service.dart';
import '../settings_service.dart';
// (no thought_provider import needed)
import 'profile_screen.dart';
import 'sort_game_screen.dart';
import 'trivia_screen.dart';

class GamesMenuScreen extends StatefulWidget {
  const GamesMenuScreen({super.key});
  @override
  State<GamesMenuScreen> createState() => _GamesMenuScreenState();
}

class _GamesMenuScreenState extends State<GamesMenuScreen> {
  int _rank = 1;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async { final r = await TriviaProgressService.instance.getRankLevel(); if (mounted) setState(()=>_rank=r); }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsService>();
    final game = context.watch<GamificationService>();
    final colors = AppColors.of(settings.theme);
    final todaySorted = settings.sortGameSortedToday();
    final lives = settings.triviaLivesRemaining;
    final reduce = settings.reduceAnimations;
    return Scaffold(
      appBar: AppBar(title: const Text('Games')),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
        Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: colors.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: colors.line)), child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Coins ${game.coinBalance}  •  Lv ${game.level}  •  Streak ${game.streak}', style: appFont(color: colors.text, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('Trivia Rank L$_rank • ${TriviaProgressService.instance.tierTitleForLevel(_rank)}', style: appFont(color: colors.mute, fontSize: 12)),
          ])),
          OutlinedButton(onPressed: () async { await Navigator.push(context, MaterialPageRoute(builder: (_)=>const ProfileScreen())); _load(); }, child: const Text('Profile')),
        ])),
        const SizedBox(height: 12),
        _gameCard(context, colors, reduce, icon: Icons.swap_vert_circle_outlined, title: 'Sort Game', subtitle: 'Sort unsorted thoughts into buckets and earn coins.', status: '$todaySorted/${EconomyConfig.sortBatchSize} sorted today, +${EconomyConfig.sortBatchReward} coins at ${EconomyConfig.sortBatchSize}', onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_)=>const SortGameScreen())); _load(); }),
        const SizedBox(height: 12),
        _gameCard(context, colors, reduce, icon: Icons.quiz_outlined, title: 'Trivia', subtitle: 'Answer questions, rank up, and earn rewards.', status: 'Hearts $lives/${EconomyConfig.livesPerDay} • Rank L$_rank', onTap: () async { await Navigator.push(context, MaterialPageRoute(builder: (_)=>const TriviaScreen())); _load(); }),
        const SizedBox(height: 12),
        Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: colors.goldBg, borderRadius: BorderRadius.circular(12), border: Border.all(color: colors.gold.withValues(alpha: .3))), child: Text('Daily: Sort ${todaySorted}/${EconomyConfig.sortBatchSize} • Trivia lives $lives/${EconomyConfig.livesPerDay} • Coins ${game.coinBalance}', style: appFont(color: colors.text, fontSize: 12))),
      ])),
    );
  }

  Widget _gameCard(BuildContext context, AppColors colors, bool reduce, {required IconData icon, required String title, required String subtitle, required String status, required VoidCallback onTap}) {
    final card = Card(child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(12), child: Padding(padding: const EdgeInsets.all(16), child: Row(children:[
      Icon(icon, size: 36, color: colors.gold),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children:[
        Text(title, style: appFont(color: colors.text, fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(subtitle, style: appFont(color: colors.mute, fontSize: 13)),
        const SizedBox(height: 6),
        Text(status, style: appFont(color: colors.gold, fontSize: 12, fontWeight: FontWeight.w600)),
      ])),
      Icon(Icons.chevron_right, color: colors.mute),
    ]))));
    if (reduce) return card;
    return TweenAnimationBuilder<double>(tween: Tween(begin: .98, end: 1), duration: const Duration(milliseconds: 220), builder: (_, v, child) => Transform.scale(scale: v, child: child), child: card);
  }
}
