import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:thought_holder_flutter/settings_service.dart';
import 'package:thought_holder_flutter/thought_provider.dart';
import 'package:thought_holder_flutter/wifi_sync_screen.dart';

void main() {
  late Directory tempDir;
  late SettingsService settings;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const MethodChannel('plugins.flutter.io/path_provider')
        .setMockMethodCallHandler((MethodCall c) async => Directory.systemTemp.path);
    const MethodChannel('plugins.it_nomads.com/flutter_secure_storage')
        .setMockMethodCallHandler((MethodCall c) async => null);
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('th_wifi_');
    Hive.init(tempDir.path);
    settings = SettingsService();
    await settings.init();
  });

  tearDownAll(() async {
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsService>.value(value: settings),
        ChangeNotifierProvider<ThoughtProvider>(create: (_) => ThoughtProvider()),
      ],
      child: const MaterialApp(home: WifiSyncScreen()),
    ));
    await tester.pump();
  }

  testWidgets('starts with two plain choices', (tester) async {
    await pump(tester);
    expect(find.textContaining('Show a code on this device'), findsOneWidget);
    expect(find.textContaining('Connect to the other device'), findsOneWidget);
  });

  testWidgets('bad address or code gets a plain message and nothing is sent', (tester) async {
    await pump(tester);
    await tester.tap(find.textContaining('Connect to the other device'));
    await tester.pump();
    await tester.tap(find.text('Sync now'));
    await tester.pump();
    expect(find.textContaining('Type the address'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Address'), '192.168.1.5:5000');
    await tester.tap(find.text('Sync now'));
    await tester.pump();
    expect(find.textContaining('10 letters and numbers'), findsOneWidget);
  });
}
