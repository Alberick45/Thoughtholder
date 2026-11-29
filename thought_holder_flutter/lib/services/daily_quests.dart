import 'package:flutter/material.dart';
import '../database_helper.dart';
import '../utils/global_error_handler.dart';
import 'achievement_service.dart';
import 'economy_config.dart';
import 'gamification_service.dart';

/// Three small things for today that connect the games to real progress:
/// sort a few thoughts, finish a task, play a trivia level.
class Quest {
  final String id;
  final String title;
  final int progress;
  final int target;
  const Quest(this.id, this.title, this.progress, this.target);
  bool get done => progress >= target;
}

class DailyQuests {
  DailyQuests._();
  static final DailyQuests instance = DailyQuests._();

  static String dayKey([DateTime? now]) {
    final n = now ?? DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  static String sortedKey([DateTime? now]) => 'sorted_day:${dayKey(now)}';
  static String triviaKey([DateTime? now]) => 'trivia_day:${dayKey(now)}';
  static String claimedKey([DateTime? now]) => 'quest_bonus:${dayKey(now)}';

  /// Pure: builds the quest list from today's numbers.
  static List<Quest> build({
    required int sorted,
    required int sortTarget,
    required int tasksDone,
    required int triviaLevels,
  }) {
    return [
      Quest('sort', 'Sort $sortTarget thoughts', sorted.clamp(0, sortTarget), sortTarget),
      Quest('task', 'Finish one task', tasksDone.clamp(0, 1), 1),
      Quest('trivia', 'Play a trivia level', triviaLevels.clamp(0, 1), 1),
    ];
  }

  static bool allDone(List<Quest> quests) => quests.isNotEmpty && quests.every((q) => q.done);

  Future<List<Quest>> today() async {
    final a = AchievementService.instance;
    return build(
      sorted: await a.counter(sortedKey()),
      sortTarget: EconomyConfig.sortBatchSize,
      tasksDone: GamificationService.instance.todayCompletedCount,
      triviaLevels: await a.counter(triviaKey()),
    );
  }

  Future<bool> bonusClaimed() async => (await AchievementService.instance.counter(claimedKey())) > 0;

  /// Pays the one-time daily bonus when every quest is done. Safe to call often.
  Future<bool> checkAndAward() async {
    try {
      if (await bonusClaimed()) return false;
      final quests = await today();
      if (!allDone(quests)) return false;
      final key = 'daily_quests:${dayKey()}';
      await DatabaseHelper.instance.awardCoins(
        amount: EconomyConfig.dailyQuestsBonusCoins,
        reason: 'daily_quests',
        refId: key,
        idempotencyKey: key,
      );
      await AchievementService.instance.bump(claimedKey());
      await GamificationService.instance.reloadCoinBalance();
      GlobalErrorHandler.messengerKey.currentState?.showSnackBar(SnackBar(
        content: Text('Daily quests complete! +${EconomyConfig.dailyQuestsBonusCoins} coins'),
        duration: const Duration(seconds: 4),
      ));
      return true;
    } catch (_) {
      return false;
    }
  }
}
