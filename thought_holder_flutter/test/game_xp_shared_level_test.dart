import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:thought_holder_flutter/database_helper.dart';
import 'package:thought_holder_flutter/services/economy_config.dart';
import 'package:thought_holder_flutter/services/gamification_service.dart';
import 'package:thought_holder_flutter/games/player_progress.dart';

/// Playing games must add to the one profile level (never start a new one),
/// and must never lose the XP already saved. Uses a throwaway database.
void main() {
  late Directory dir;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    dir = await Directory.systemTemp.createTemp('th_gamexp_');
    const MethodChannel('plugins.flutter.io/path_provider')
        .setMockMethodCallHandler((MethodCall c) async => dir.path);
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // Own database folder, so XP written here never leaks into other test files.
    await databaseFactory.setDatabasesPath(dir.path);
    await DatabaseHelper.instance.close();
  });

  tearDownAll(() async {
    await DatabaseHelper.instance.close();
    try {
      await dir.delete(recursive: true);
    } catch (_) {}
  });

  test('game XP adds to the saved total, keeps the level, and respects the daily cap', () async {
    // A player who already has XP (about level 4) from before.
    final db = await DatabaseHelper.instance.database;
    await db.insert('gamification_meta', {'key': 'total_xp', 'value': '700'});
    final g = GamificationService.instance;
    await g.init();
    expect(g.totalXp, 700);
    final levelBefore = g.level;
    expect(levelBefore, greaterThanOrEqualTo(4));

    // One game: adds exactly what the table says, level never drops.
    final r = g.awardGameXp('word_sprint', 10);
    expect(r.xp, xpFor('word_sprint', 10));
    expect(g.totalXp, 700 + r.xp);
    expect(g.level, greaterThanOrEqualTo(levelBefore));

    // Many games in one day stop at the daily cap and never go past it.
    var granted = r.xp;
    for (var i = 0; i < 40; i++) {
      granted += g.awardGameXp('word_sprint', 10).xp;
    }
    expect(granted, EconomyConfig.gameDailyXpCap);
    expect(g.totalXp, 700 + EconomyConfig.gameDailyXpCap);
    expect(g.awardGameXp('quick_math', 30).xp, 0);

    // It is saved: a fresh read of the database holds the new total.
    // The saves run in the background, so wait for them (a slow machine needs longer than 300 ms).
    final want = '${700 + EconomyConfig.gameDailyXpCap}';
    Object? saved;
    for (var i = 0; i < 50; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final rows = await db.query('gamification_meta', where: 'key = ?', whereArgs: ['total_xp']);
      saved = rows.single['value'];
      if (saved == want) break;
    }
    expect(saved, want);
  });
}
