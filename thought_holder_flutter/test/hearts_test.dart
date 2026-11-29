import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:thought_holder_flutter/services/economy_config.dart';
import 'package:thought_holder_flutter/settings_service.dart';

void main() {
  late SettingsService s;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final dir = await Directory.systemTemp.createTemp('th_hearts_');
    const MethodChannel('plugins.it_nomads.com/flutter_secure_storage')
        .setMockMethodCallHandler((MethodCall c) async => null);
    Hive.init(dir.path);
    s = SettingsService();
    await s.init();
  });

  test('a new day gives the daily hearts', () async {
    await s.ensureTriviaLivesForToday(defaultLives: EconomyConfig.livesPerDay);
    expect(s.hearts, greaterThanOrEqualTo(EconomyConfig.livesPerDay));
  });

  test('spending a heart works until none are left, then refuses', () async {
    await s.setTriviaLivesRemaining(2);
    expect(await s.spendHeart(), isTrue);
    expect(await s.spendHeart(), isTrue);
    expect(s.hearts, 0);
    expect(await s.spendHeart(), isFalse);
    expect(s.hearts, 0);
  });

  test('earned hearts add up but stop at the cap', () async {
    await s.setTriviaLivesRemaining(8);
    expect(await s.addHearts(1, cap: EconomyConfig.heartsCap), 1);
    expect(await s.addHearts(5, cap: EconomyConfig.heartsCap), 1); // only room for one more
    expect(s.hearts, EconomyConfig.heartsCap);
    expect(await s.addHearts(1, cap: EconomyConfig.heartsCap), 0);
  });

  test('refilling for today never takes earned extra hearts away', () async {
    await s.setTriviaLivesRemaining(9);
    await s.ensureTriviaLivesForToday(defaultLives: EconomyConfig.livesPerDay);
    expect(s.hearts, 9);
  });
}
