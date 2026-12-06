import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:thought_holder_flutter/settings_service.dart';

class _Quiet extends SettingsService {
  @override
  Future<void> persistHearts(int value) async {}
}

void main() {
  late SettingsService s;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final dir = await Directory.systemTemp.createTemp('th_bonus_');
    // ignore: deprecated_member_use
    const MethodChannel('plugins.flutter.io/path_provider').setMockMethodCallHandler((MethodCall c) async => dir.path);
    // ignore: deprecated_member_use
    const MethodChannel('plugins.it_nomads.com/flutter_secure_storage').setMockMethodCallHandler((MethodCall c) async => null);
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await databaseFactory.setDatabasesPath(dir.path);
    Hive.init(dir.path);
    s = _Quiet();
    await s.init();
  });

  test('the thought prize is taken once a day, and two halves make a heart', () async {
    await s.setTriviaLivesRemaining(0);
    final d1 = DateTime(2026, 12, 6, 10);
    final first = await s.takeThoughtBonus(now: d1);
    expect(first, isNotNull);
    expect(s.hearts, 0);
    expect(s.hasHalfHeart, isTrue);
    expect(await s.takeThoughtBonus(now: DateTime(2026, 12, 6, 22)), isNull); // same day
    expect(s.hearts, 0);

    final second = await s.takeThoughtBonus(now: DateTime(2026, 12, 7, 8));
    expect(second!.streak, 2);
    expect(s.hearts, 1);
    expect(s.hasHalfHeart, isFalse);
  });

  test('Task Sprint pays in halves and stops at the daily limit', () async {
    await s.setTriviaLivesRemaining(0);
    final day = DateTime(2026, 12, 20, 9);
    expect(await s.earnSprintHalves(2, now: day), 2);
    expect(await s.earnSprintHalves(1, now: day), 1);
    expect(await s.earnSprintHalves(2, now: day), 1); // only one left of four
    expect(await s.earnSprintHalves(1, now: day), 0);
    expect(s.hearts, 2);
    // A new day pays again.
    expect(await s.earnSprintHalves(1, now: DateTime(2026, 12, 21, 9)), 1);
  });
}
