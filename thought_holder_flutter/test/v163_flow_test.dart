import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:thought_holder_flutter/background_recording_service.dart';
import 'package:thought_holder_flutter/connect_groq_modal.dart';
import 'package:thought_holder_flutter/onboarding_screen.dart';
import 'package:thought_holder_flutter/settings_service.dart';
import 'package:thought_holder_flutter/thought_provider.dart';
import 'package:thought_holder_flutter/widgets/main_picker_sheet.dart';

Map<String, dynamic> _t(String id, String text, {String? bucket, int done = 0, int trashed = 0, int at = 1}) => {
      'id': id,
      'title': text,
      'content': text,
      'bucket': bucket,
      'done': done,
      'trashed': trashed,
      'status': 'active',
      'created_at': at,
    };

class _Fake extends ThoughtProvider {
  final List<Map<String, dynamic>> items;
  final List<String> filed = [];
  _Fake(this.items);
  @override
  List<Map<String, dynamic>> get thoughts => items;
  @override
  List<Map<String, dynamic>> get mainThoughts => items.where((t) => t['bucket'] == 'Main').toList();
  @override
  Future<void> fileThought(String id, String bucket) async => filed.add('$id>$bucket');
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
    tempDir = await Directory.systemTemp.createTemp('th_v163_');
    Hive.init(tempDir.path);
    settings = SettingsService();
    await settings.init();
  });

  tearDownAll(() async {
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  group('pickableForMain', () {
    final all = [
      _t('1', 'Buy milk', bucket: 'Errands', at: 1),
      _t('2', 'Write report', bucket: 'Main', at: 2),
      _t('3', 'Call the bank', at: 3),
      _t('4', 'Old finished', done: 1, at: 4),
      _t('5', 'In the bin', trashed: 1, at: 5),
    ];

    test('offers only open, non-trashed ideas that are not already Main, newest first', () {
      final ids = pickableForMain(all, '').map((t) => t['id']).toList();
      expect(ids, ['3', '1']);
    });

    test('search matches every word, case-insensitively', () {
      expect(pickableForMain(all, 'BANK').map((t) => t['id']), ['3']);
      expect(pickableForMain(all, 'buy milk').map((t) => t['id']), ['1']);
      expect(pickableForMain(all, 'buy bank'), isEmpty);
    });
  });

  testWidgets('picker adds the chosen ideas to Main', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final provider = _Fake([_t('1', 'Buy milk', bucket: 'Errands'), _t('3', 'Call the bank')]);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsService>.value(value: settings),
        ChangeNotifierProvider<ThoughtProvider>.value(value: provider),
      ],
      child: const MaterialApp(home: Scaffold(body: MainPickerSheet())),
    ));
    await tester.pump();
    expect(find.text('Choose at least one'), findsOneWidget);
    await tester.tap(find.text('Call the bank'));
    await tester.pump();
    expect(find.text('Add 1 to Main'), findsOneWidget);
    await tester.tap(find.text('Add 1 to Main'));
    await tester.pump();
    expect(provider.filed, ['3>Main']);
  });

  testWidgets('tour has pages, Skip marks it seen', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    unawaited(settings.setHasSeenWelcomeTour(false));
    await tester.pumpWidget(ChangeNotifierProvider<SettingsService>.value(
      value: settings,
      child: MaterialApp(
        home: Builder(
          builder: (c) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(c, MaterialPageRoute(builder: (_) => const OnboardingScreen())),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text(kTourPages.first.title), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text(kTourPages[1].title), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(settings.hasSeenWelcomeTour, isTrue);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('with no Groq key the user is told plainly what is missing', (tester) async {
    await tester.pumpWidget(ChangeNotifierProvider<SettingsService>.value(
      value: settings,
      child: MaterialApp(
        home: Builder(
          builder: (c) => Scaffold(
            body: TextButton(onPressed: () => showGroqKeyNeeded(c), child: const Text('go')),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('Voice notes need a free Groq key'), findsOneWidget);
    expect(find.textContaining('free'), findsWidgets);
    expect(find.text('Set it up'), findsOneWidget);
    expect(BackgroundRecordingService.missingKeyMessage, contains('Groq key'));
  });
}
