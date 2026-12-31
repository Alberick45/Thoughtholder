import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:thought_holder_flutter/gamification_provider.dart';
import 'package:thought_holder_flutter/navigation_service.dart';
import 'package:thought_holder_flutter/services/gamification_service.dart';
import 'package:thought_holder_flutter/settings_service.dart';
import 'package:thought_holder_flutter/sound_service.dart';
import 'package:thought_holder_flutter/thought_provider.dart';
import 'package:thought_holder_flutter/today_screen.dart';
import 'package:thought_holder_flutter/utils/today_list.dart';

class _Fake extends ThoughtProvider {
  final List<Map<String, dynamic>> items;
  final List<String> filed = [];
  final List<String> created = [];
  _Fake(this.items);
  @override
  List<Map<String, dynamic>> get thoughts => items;
  @override
  List<Map<String, dynamic>> get mainThoughts => items.where((t) => t['bucket'] == 'Main').toList();
  @override
  List<Map<String, dynamic>> get unsortedThoughts => items.where((t) => t['bucket'] == null).toList();
  @override
  Future<void> fileThought(String id, String bucket) async => filed.add('$id->$bucket');
  @override
  Future<Map<String, dynamic>> addThought(String content, String type,
      {String tags = '', String? bucket, String? recurrence, int? reminderAt, int? dueAt, String? actionText,
      String? measureText, int? deadlineAt, String? triggerText, String? intentType, double? intentConfidence,
      String? subStepsJson, int? nextSubStepIndex, int? goalTarget, String? goalUnit}) async {
    created.add('$content|$bucket');
    return {'id': 'new${created.length}'};
  }
}

Map<String, dynamic> _t(String id, String text, {String? bucket}) => {
      'id': id, 'thought_id': 'LOG-$id', 'content': text, 'title': text, 'title_source': 'user',
      'bucket': bucket, 'created_at': DateTime(2026, 1, 1).millisecondsSinceEpoch,
      'type': 'text', 'status': 'active', 'done': 0, 'trashed': 0,
    };

void main() {
  late Directory tempDir;
  late SettingsService settings;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const MethodChannel('plugins.flutter.io/path_provider')
        .setMockMethodCallHandler((MethodCall c) async => Directory.systemTemp.path);
    const MethodChannel('plugins.it_nomads.com/flutter_secure_storage').setMockMethodCallHandler((MethodCall c) async => null);
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    tempDir = await Directory.systemTemp.createTemp('th_today_');
    Hive.init(tempDir.path);
    settings = SettingsService();
    await settings.init();
  });

  tearDownAll(() async {
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  Future<_Fake> pump(WidgetTester tester, List<Map<String, dynamic>> items) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final fake = _Fake(items);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThoughtProvider>.value(value: fake),
        ChangeNotifierProvider(create: (_) => GamificationProvider()),
        ChangeNotifierProvider<GamificationService>.value(value: GamificationService.instance),
        ChangeNotifierProvider(create: (_) => NavigationNotifier()),
        ChangeNotifierProvider<SettingsService>.value(value: settings),
        ChangeNotifierProvider<SoundService>.value(value: SoundService.instance),
      ],
      child: const MaterialApp(home: Scaffold(body: TodayScreen())),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    return fake;
  }

  testWidgets('seven Main tasks: five show, two wait under Also on Main', (tester) async {
    await pump(tester, [for (var i = 1; i <= 7; i++) _t('$i', 'Task number $i', bucket: 'Main')]);
    expect(tester.takeException(), isNull);
    for (var i = 1; i <= 5; i++) {
      expect(find.text('Task number $i'), findsOneWidget, reason: 'task $i is in the first five');
    }
    expect(find.text('Task number 6'), findsNothing);
    expect(find.textContaining('Also on Main (2)'), findsOneWidget);
    expect(find.text('Start focus (5 tasks)'), findsOneWidget);

    await tester.tap(find.textContaining('Also on Main (2)'));
    await tester.pump();
    expect(find.text('Task number 6'), findsOneWidget);
    expect(find.text('Task number 7'), findsOneWidget);
  });

  testWidgets('five or fewer: no fold at all', (tester) async {
    await pump(tester, [for (var i = 1; i <= 3; i++) _t('$i', 'Small $i', bucket: 'Main')]);
    expect(find.textContaining('Also on Main'), findsNothing);
  });

  testWidgets('a task from yesterday is asked about, can wait on the list, and come back', (tester) async {
    final yesterday = dayNumber(DateTime.now().subtract(const Duration(days: 1)));
    await settings.applyTodayMarks({
      'old': [yesterday, 1]
    });
    await pump(tester, [_t('old', 'Ring the bank', bucket: 'Main')]);
    expect(find.text('You planned this before. Did you do it?'), findsOneWidget);
    expect(find.textContaining('Start focus'), findsNothing);

    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Did you do it?'), findsNothing);
    await tester.tap(find.textContaining('On your list, not today (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to today'));
    await tester.pumpAndSettle();
    expect(find.text('Start focus'), findsOneWidget);

    await tester.tap(find.byTooltip('Not today'));
    await tester.pumpAndSettle();
    expect(find.text('Off today. Still on your list.'), findsOneWidget);
    expect(find.textContaining('Start focus'), findsNothing);
  });

  testWidgets('Plan my day: a typed line is matched to an existing idea and pinned to Main', (tester) async {
    final fake = await pump(tester, [
      _t('v', 'Call mum about the visa form'),
      _t('g', 'Go to the gym on Thursday'),
      _t('m1', 'Existing main task', bucket: 'Main'),
    ]);
    await tester.tap(find.text('Plan my day').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ring mum about the visa form\nrenew car insurance');
    await tester.pump();
    await tester.tap(find.text('Match with my ideas'));
    await tester.pumpAndSettle();

    expect(find.text('Call mum about the visa form'), findsOneWidget); // the matched idea is offered
    expect(find.textContaining('No match. Save it as a new idea'), findsOneWidget); // second line has none
    expect(find.text('Put 2 on today'), findsOneWidget);

    await tester.tap(find.text('Put 2 on today'));
    await tester.pumpAndSettle();
    expect(fake.filed, ['v->Main']);
    expect(fake.created, ['renew car insurance|Main']);
    // The tidy-up question appears for the other Main task, with nothing deleted yet.
    expect(find.text('Keep today clear?'), findsOneWidget);
    await tester.tap(find.text('Keep them on Main'));
    await tester.pumpAndSettle();
  });
}
