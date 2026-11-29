import 'package:sqflite/sqflite.dart';
import '../database_helper.dart';
import 'package:flutter/material.dart';
import '../utils/global_error_handler.dart';
import 'achievement_config.dart';
import 'daily_quests.dart';
import 'gamification_service.dart';
import 'trivia_progress_service.dart';
// economy_config unused here

class AchievementService {
  AchievementService._();
  static final AchievementService instance = AchievementService._();

  Future<List<Map<String, dynamic>>> fetchAll() async {
    final db = await DatabaseHelper.instance.database;
    return db.query('achievements');
  }

  Future<Map<String, int>> getProgressMap() async {
    final rows = await fetchAll();
    final out = <String, int>{};
    for (final r in rows) { out[r['id'] as String] = (r['progress'] as num?)?.toInt() ?? 0; }
    return out;
  }

  Future<Set<String>> getUnlockedIds() async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query('achievements', where: 'unlocked_at IS NOT NULL');
    return rows.map((r) => r['id'] as String).toSet();
  }

  Future<AchievementDef?> _unlock(Database db, AchievementDef def, int progress) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final existing = await db.query('achievements', where: 'id=?', whereArgs: [def.id], limit: 1);
    final alreadyUnlocked = existing.isNotEmpty && existing.first['unlocked_at'] != null;
    await db.insert('achievements', {'id': def.id, 'unlocked_at': existing.isNotEmpty ? existing.first['unlocked_at'] ?? now : now, 'progress': progress}, conflictAlgorithm: ConflictAlgorithm.replace);
    if (alreadyUnlocked) return null;
    await DatabaseHelper.instance.awardCoins(amount: def.coinReward, reason: 'achievement', refId: 'ach_${def.id}', idempotencyKey: 'ach_${def.id}');
    return def;
  }

  Future<List<AchievementDef>> checkAndUnlock({required Map<String, int> progressById}) async {
    final db = await DatabaseHelper.instance.database;
    final unlocked = <AchievementDef>[];
    for (final def in AchievementConfig.all) {
      final p = (progressById[def.id] ?? 0).clamp(0, 1000000000);
      final existing = await db.query('achievements', where: 'id=?', whereArgs: [def.id], limit: 1);
      final wasUnlocked = existing.isNotEmpty && existing.first['unlocked_at'] != null;
      final progressToStore = p < def.target ? p : def.target;
      if (!wasUnlocked && p >= def.target) {
        final got = await _unlock(db, def, progressToStore);
        if (got != null) unlocked.add(got);
      } else {
        await db.insert('achievements', {'id': def.id, 'unlocked_at': existing.isNotEmpty ? existing.first['unlocked_at'] : null, 'progress': progressToStore}, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    }
    return unlocked;
  }

  // --- Counters (stored in the trivia_rank key/value table) ---
  /// Bumped whenever a counter changes so screens (Today) can refresh.
  static final ValueNotifier<int> changes = ValueNotifier<int>(0);

  Future<int> counter(String key) async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query('trivia_rank', where: 'key=?', whereArgs: [key], limit: 1);
    if (rows.isEmpty) return 0;
    return int.tryParse(rows.first['value']?.toString() ?? '') ?? 0;
  }

  Future<void> bump(String key, [int by = 1]) async {
    final db = await DatabaseHelper.instance.database;
    final current = await counter(key);
    await db.insert('trivia_rank', {'key': key, 'value': '${current + by}'}, conflictAlgorithm: ConflictAlgorithm.replace);
    changes.value++;
  }

  /// Recomputes progress for every achievement, unlocks any that reached target
  /// (paying the coin reward once via the ledger) and shows a toast per unlock.
  Future<List<AchievementDef>> refresh() async {
    try {
      final t = await TriviaProgressService.instance.getState();
      final sorted = await counter('sorted_total');
      final mainDays = await counter('main_days');
      final expert = await counter('expert_correct');
      final streak = GamificationService.instance.streak;
      final correct = (t['totalCorrect'] as int?) ?? 0;
      final rank = (t['rankLevel'] as int?) ?? 1;
      final progress = <String, int>{
        'first_sort': sorted,
        'sort_10': sorted,
        'sort_50': sorted,
        'sort_1000': sorted,
        'trivia_first_correct': correct,
        'trivia_100_correct': correct,
        'trivia_500_correct': correct,
        'trivia_50_streak': (t['bestStreak'] as int?) ?? 0,
        'trivia_10_perfect': (t['perfectLevelsInRow'] as int?) ?? 0,
        'trivia_level_2': rank,
        'trivia_level_10': rank,
        'trivia_level_50': rank,
        'streak_3': streak,
        'streak_7': streak,
        'streak_30': streak,
        'main_first': mainDays,
        'main_30_days': mainDays,
        'expert_50_correct': expert,
      };
      final unlocked = await checkAndUnlock(progressById: progress);
      for (final a in unlocked) {
        GlobalErrorHandler.messengerKey.currentState?.showSnackBar(SnackBar(
          content: Text('Achievement unlocked: ${a.name} (+${a.coinReward} coins)'),
          duration: const Duration(seconds: 4),
        ));
      }
      if (unlocked.isNotEmpty) {
        await GamificationService.instance.reloadCoinBalance();
      }
      await DailyQuests.instance.checkAndAward();
      changes.value++;
      return unlocked;
    } catch (_) {
      return const [];
    }
  }
}
