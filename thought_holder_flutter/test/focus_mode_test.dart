import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:thought_holder_flutter/focus_screen.dart';
import 'package:thought_holder_flutter/navigation_service.dart';
import 'package:thought_holder_flutter/services/gamification_service.dart';
import 'package:thought_holder_flutter/today_screen.dart';
import 'package:thought_holder_flutter/settings_service.dart';
import 'package:thought_holder_flutter/thought_provider.dart';
import 'package:thought_holder_flutter/utils/sub_steps.dart';

class _FakeProvider extends ThoughtProvider {
  final List<Map<String, dynamic>> items;
  final List<String> doneIds = [];
  _FakeProvider(this.items);

  @override
  List<Map<String, dynamic>> get thoughts => items;

  @override
  List<Map<String, dynamic>> get mainThoughts => items;

  @override
  List<Map<String, dynamic>> get unsortedThoughts => const [];

  @override
  Future<void> updateActionPlan(
    String id, {
    String? actionText,
    String? measureText,
    DateTime? deadlineAt,
    bool clearDeadline = false,
    String? triggerText,
    String? intentType,
    double? intentConfidence,
    String? subStepsJson,
    int? nextSubStepIndex,
    int? goalTarget,
    bool clearGoalTarget = false,
    String? goalUnit,
    bool clearGoalUnit = false,
  }) async {
    final t = items.firstWhere((e) => e['id'] == id);
    if (subStepsJson != null) t['sub_steps'] = subStepsJson;
    if (nextSubStepIndex != null) t['next_sub_step_index'] = nextSubStepIndex;
    notifyListeners();
  }

  @override
  Future<int> markDone(String id, bool done) async {
    doneIds.add(id);
    final t = items.firstWhere((e) => e['id'] == id);
    t['done'] = done ? 1 : 0;
    notifyListeners();
    return 0; // no XP => no reward overlay in tests
  }
}

Map<String, dynamic> _task(String id, String title, {List<String> steps = const [], int idx = 0}) => {
      'id': id,
      'title': title,
      'title_source': 'user',
      'content': title,
      'bucket': 'Main',
      'done': 0,
      'sub_steps': steps.isEmpty ? null : encodeSubSteps(steps),
      'next_sub_step_index': idx,
    };

void main() {
  group('sub-step helpers', () {
    test('parseSubSteps tolerates null, junk and blanks', () {
      expect(parseSubSteps(null), isEmpty);
      expect(parseSubSteps(''), isEmpty);
      expect(parseSubSteps('not json'), isEmpty);
      expect(parseSubSteps('["a"," ","b"]'), ['a', 'b']);
    });
    test('encode then parse round-trips and trims', () {
      expect(parseSubSteps(encodeSubSteps([' one ', '', 'two'])), ['one', 'two']);
    });
    test('currentStepIndex clamps to the list', () {
      expect(currentStepIndex(null, 3), 0);
      expect(currentStepIndex(2, 3), 2);
      expect(currentStepIndex(9, 3), 3); // all steps finished
      expect(currentStepIndex(-4, 3), 0);
      expect(currentStepIndex(5, 0), 0);
    });
    test('deferToEnd moves one item to the back and leaves the rest in order', () {
      expect(deferToEnd(['a', 'b', 'c'], 0), ['b', 'c', 'a']);
      expect(deferToEnd(['a'], 0), ['a']);
      expect(deferToEnd(['a', 'b'], 5), ['a', 'b']);
    });
    test('formatClock', () {
      expect(formatClock(const Duration(minutes: 5)), '05:00');
      expect(formatClock(const Duration(seconds: 65)), '01:05');
      expect(formatClock(const Duration(seconds: -3)), '00:00');
    });
  });

  group('FocusScreen', () {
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
      tempDir = await Directory.systemTemp.createTemp('th_focus_test_');
      Hive.init(tempDir.path);
      settings = SettingsService();
      await settings.init();
    });

    tearDownAll(() async {
      await Hive.close();
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    });

    Future<void> pump(WidgetTester tester, _FakeProvider provider, List<String> ids) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsService>.value(value: settings),
          ChangeNotifierProvider<ThoughtProvider>.value(value: provider),
        ],
        child: MaterialApp(home: FocusScreen(taskIds: ids)),
      ));
      await tester.pump();
    }

    testWidgets('walks a task through its steps, then finishes it', (tester) async {
      final provider = _FakeProvider([
        _task('a', 'Write report', steps: ['Open the doc', 'Write one paragraph']),
        _task('b', 'Call the bank'),
      ]);
      await pump(tester, provider, ['a', 'b']);

      expect(find.text('1 of 2'), findsOneWidget);
      expect(find.text('Open the doc'), findsWidgets); // current step is the big card
      expect(find.text('Step done'), findsOneWidget);

      await tester.tap(find.text('Step done'));
      await tester.pump();
      expect(provider.items.first['next_sub_step_index'], 1);
      expect(find.text('Finish task'), findsOneWidget); // now on the last step

      await tester.tap(find.text('Finish task'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(provider.doneIds, ['a']);
      expect(find.text('Call the bank'), findsWidgets); // moved on to the next task
      expect(find.text('2 of 2'), findsOneWidget);
    });

    testWidgets('"Not now" sends the task to the back without finishing it', (tester) async {
      final provider = _FakeProvider([_task('a', 'First thing'), _task('b', 'Second thing')]);
      await pump(tester, provider, ['a', 'b']);
      expect(find.text('First thing'), findsWidgets);

      await tester.tap(find.text('Not now'));
      await tester.pump();
      expect(find.text('Second thing'), findsWidgets);
      expect(provider.doneIds, isEmpty);
    });

    testWidgets('a lone task cannot be deferred', (tester) async {
      final provider = _FakeProvider([_task('a', 'Only thing')]);
      await pump(tester, provider, ['a']);
      final btn = tester.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Not now'));
      expect(btn.onPressed, isNull);
    });

    testWidgets('completing the last task shows the session summary', (tester) async {
      final provider = _FakeProvider([_task('a', 'Only thing')]);
      await pump(tester, provider, ['a']);
      await tester.tap(find.text('Done'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Focus session done'), findsOneWidget);
      expect(find.text('Back to Today'), findsOneWidget);
    });

    testWidgets('empty queue shows a gentle message, not a crash', (tester) async {
      final provider = _FakeProvider([]);
      await pump(tester, provider, []);
      expect(find.text('Nothing to focus on'), findsOneWidget);
    });

    testWidgets('Today shows measurable progress and a Start focus button', (tester) async {
      final provider = _FakeProvider([
        _task('a', 'Write report', steps: ['Open the doc', 'Write one paragraph'], idx: 1),
        _task('b', 'Call the bank'),
        {..._task('c', 'Pay rent'), 'done': 1},
      ]);
      tester.view.physicalSize = const Size(420, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsService>.value(value: settings),
          ChangeNotifierProvider<ThoughtProvider>.value(value: provider),
          ChangeNotifierProvider<NavigationNotifier>(create: (_) => NavigationNotifier()),
          ChangeNotifierProvider<GamificationService>.value(value: GamificationService.instance),
        ],
        child: const MaterialApp(home: Scaffold(body: TodayScreen())),
      ));
      await tester.pump();

      expect(find.text('1 of 3 done'), findsOneWidget);
      expect(find.text('Start focus (2 tasks)'), findsOneWidget);
      expect(find.text('Start here'), findsOneWidget);
      expect(find.text('Step 2 of 2'), findsOneWidget); // step counter on the task that has steps
      expect(find.text('Pay rent'), findsOneWidget); // listed under Done today
    });

    testWidgets('Today with no Main tasks invites the user to choose some', (tester) async {
      final provider = _FakeProvider([]);
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsService>.value(value: settings),
          ChangeNotifierProvider<ThoughtProvider>.value(value: provider),
          ChangeNotifierProvider<NavigationNotifier>(create: (_) => NavigationNotifier()),
          ChangeNotifierProvider<GamificationService>.value(value: GamificationService.instance),
        ],
        child: const MaterialApp(home: Scaffold(body: TodayScreen())),
      ));
      await tester.pump();
      expect(find.text('Nothing planned yet'), findsOneWidget);
      expect(find.text('Open Library'), findsOneWidget);
      expect(find.textContaining('Start focus'), findsNothing);
    });
  });
}
