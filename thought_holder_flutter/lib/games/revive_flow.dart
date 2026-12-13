import 'package:flutter/material.dart';
import '../app_theme.dart';
import '../services/gamification_service.dart';
import '../settings_service.dart';
import 'daily_game.dart';

/// Hearts are lives. With none left, a game can offer one paid revive (two a day), and after
/// that you are done until tomorrow. Returns true when a heart was bought and play can go on.
Future<bool> offerRevive(BuildContext context, SettingsService settings) async {
  final game = GamificationService.instance;
  final used = settings.revivesUsedToday;
  final cost = ReviveRules.costFor(used);
  final colors = AppColors.of(settings.theme);
  final coins = game.coinBalance;
  final canPay = cost != null && coins >= cost;

  final yes = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: colors.card,
      title: Row(children: [
        Icon(Icons.heart_broken, color: colors.bad),
        const SizedBox(width: 10),
        Expanded(child: Text('Out of hearts', style: appFont(color: colors.text, fontWeight: FontWeight.w800, fontSize: 18))),
      ]),
      content: Text(
        cost == null
            ? 'You have used both revives today, so you are done playing until tomorrow. A fresh set of hearts arrives then. '
                'Sorting thoughts earns coins for the next time.'
            : 'Hearts are your lives for the day. You can pay $cost coins for one more heart '
                '(revive ${used + 1} of ${ReviveRules.perDay} today). You have $coins coins.'
                '${canPay ? '' : '\nYou need ${cost - coins} more. Sorting thoughts earns coins.'}',
        style: appFont(color: colors.mute, fontSize: 14, height: 1.4),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Done for today')),
        if (cost != null)
          FilledButton(onPressed: canPay ? () => Navigator.pop(ctx, true) : null, child: Text('Revive ($cost)')),
      ],
    ),
  );
  if (yes != true || cost == null) return false;
  final paid = await game.spendCoins(cost, 'game_revive', refId: 'revive:${DateTime.now().millisecondsSinceEpoch}');
  if (!paid) return false;
  await settings.recordRevive();
  await settings.addHearts(1);
  return true;
}
