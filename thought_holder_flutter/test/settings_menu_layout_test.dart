import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:thought_holder_flutter/settings/settings_menu.dart';
import 'package:thought_holder_flutter/settings_service.dart';
import 'package:thought_holder_flutter/thought_provider.dart';

class _Fake extends ThoughtProvider {
  @override
  List<Map<String, dynamic>> get buckets => [
        {'name': 'Raw', 'icon': 'folder'},
        {'name': 'Work', 'icon': 'folder'},
      ];
}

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
    tempDir = await Directory.systemTemp.createTemp('th_menu_');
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
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsService>.value(value: settings),
        ChangeNotifierProvider<ThoughtProvider>.value(value: _Fake()),
      ],
      child: const MaterialApp(home: Scaffold(body: SettingsMenuScreen())),
    ));
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('settings are grouped under short headings, not one flat list of ten', (tester) async {
    await pump(tester);
    expect(find.text('EVERYDAY'), findsOneWidget);
    expect(find.text('YOUR IDEAS'), findsOneWidget);
    expect(find.text('DATA AND DEVICES'), findsOneWidget);
    expect(find.text('ADVANCED'), findsOneWidget);
    for (final t in [
      'Look and feel', 'Notifications', 'Sounds', 'Gestures',
      'Ideas and buckets', 'Voice and AI', 'Updates and safety', 'Devices and backup',
    ]) {
      expect(find.text(t), findsOneWidget, reason: t);
    }
  });

  testWidgets('technical items are hidden until Advanced is opened', (tester) async {
    await pump(tester);
    expect(find.text('Diagnostics'), findsNothing);
    await tester.tap(find.text('Show'));
    await tester.pump();
    expect(find.text('Diagnostics'), findsOneWidget);
    await tester.tap(find.text('Hide'));
    await tester.pump();
    expect(find.text('Diagnostics'), findsNothing);
  });

  testWidgets('order follows how often people need things: everyday first, data last', (tester) async {
    await pump(tester);
    double y(String t) => tester.getTopLeft(find.text(t)).dy;
    expect(y('Look and feel'), lessThan(y('Ideas and buckets')));
    expect(y('Ideas and buckets'), lessThan(y('Updates and safety')));
    expect(y('Updates and safety'), lessThan(y('ADVANCED')));
  });

  testWidgets('notifications row shows a live summary', (tester) async {
    await pump(tester);
    expect(find.textContaining('Nudges'), findsOneWidget);
    expect(find.textContaining('reminders'), findsOneWidget);
  });
}
