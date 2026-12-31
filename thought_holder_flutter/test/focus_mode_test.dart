import 'dart:async';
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
import 'package:thought_holder_flutter/utils/snooze.dart';
import 'package:thought_holder_flutter/utils/sub_steps.dart';

/// Skips the disk write for snoozes (see SettingsService.persistSnoozes).
class _TestSettings extends SettingsService {
  @override
  Future<void> persistSnoozes(Map<String, int> m) async {}
  @override
  Future<void> persistStartHere(String? id) async {}
}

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
    test('snooze times: an hour, this evening, tomorrow morning', () {
      final morning = DateTime(2026, 3, 10, 9, 30);
      expect(snoozeUntil(SnoozeChoice.inOneHour, morning), DateTime(2026, 3, 10, 10, 30));
      expect(snoozeUntil(SnoozeChoice.thisEvening, morning), DateTime(2026, 3, 10, 18));
      expect(snoozeUntil(SnoozeChoice.tomorrowMorning, morning), DateTime(2026, 3, 11, 9));
    });
    test('evening snooze rolls to tomorrow morning once evening has started', () {
      final late = DateTime(2026, 3, 10, 20, 15);
      expect(eveningAvailable(late), isFalse);
      expect(snoozeUntil(SnoozeChoice.thisEvening, late), DateTime(2026, 3, 11, 9));
    });
    test('snooze labels say today or tomorrow in plain words', () {
      final now = DateTime(2026, 3, 10, 9, 30);
      expect(snoozeLabel(DateTime(2026, 3, 10, 18), now), '6 PM');
      expect(snoozeLabel(DateTime(2026, 3, 10, 12, 5), now), '12:05 PM');
      expect(snoozeLabel(DateTime(2026, 3, 11, 9), now), 'tomorrow 9 AM');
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
      // Own database folder: test files run side by side and must not share one database file.
      await databaseFactory.setDatabasesPath(tempDir.path);
      Hive.init(tempDir.path);
      settings = _TestSettings();
      await settings.init();
    });

    tearDownAll(() async {
      await Hive.close();
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    });

    setUp(() async {
      for (final id in ['a', 'b', 'c']) {
        await settings.unsnoozeTask(id);
      }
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

    testWidgets('"Not now" > "Later this session" sends the task to the back without finishing it', (tester) async {
      final provider = _FakeProvider([_task('a', 'First thing'), _task('b', 'Second thing')]);
      await pump(tester, provider, ['a', 'b']);
      expect(find.text('First thing'), findsWidgets);

      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(find.text('Not now is okay'), findsOneWidget);
      await tester.tap(find.text('Later this session'));
      await tester.pumpAndSettle();
      expect(find.text('Second thing'), findsWidgets);
      expect(provider.doneIds, isEmpty);
      expect(settings.isSnoozed('a'), isFalse);
    });

    testWidgets('snoozing a task removes it from focus and remembers it', (tester) async {
      final provider = _FakeProvider([_task('a', 'First thing'), _task('b', 'Second thing')]);
      await pump(tester, provider, ['a', 'b']);

      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tomorrow morning'));
      await tester.pumpAndSettle();

      expect(settings.isSnoozed('a'), isTrue);
      expect(find.text('Second thing'), findsWidgets);
      expect(provider.doneIds, isEmpty); // snoozing is never "done"
    });

    testWidgets('a lone task can be snoozed and the summary stays kind', (tester) async {
      final provider = _FakeProvider([_task('a', 'Only thing')]);
      await pump(tester, provider, ['a']);

      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(find.text('Later this session'), findsNothing); // nothing to reorder with
      await tester.tap(find.text('Tomorrow morning'));
      await tester.pumpAndSettle();

      expect(find.text('All set for now'), findsOneWidget);
      expect(settings.isSnoozed('a'), isTrue);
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
        {..._task('c', 'Pay rent'), 'done': 1, 'done_at': DateTime.now().millisecondsSinceEpoch},
        {..._task('d', 'Old chore'), 'done': 1, 'done_at': DateTime(2020).millisecondsSinceEpoch},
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
      expect(find.text('Start here'), findsNWidgets(2)); // the tag on the first task, a button on the other
      expect(find.text('Step 2 of 2'), findsOneWidget); // step counter on the task that has steps
      expect(find.text('Pay rent'), findsNothing); // folded away until asked for
      await tester.scrollUntilVisible(find.text('Done today (1)'), 200, scrollable: find.byType(Scrollable).first);
      // Bring it well inside the screen before tapping.
      await tester.ensureVisible(find.text('Done today (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done today (1)'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Pay rent'), 100, scrollable: find.byType(Scrollable).first);
      expect(find.text('Pay rent'), findsOneWidget);
      expect(find.text('Old chore'), findsNothing); // finished long ago
    });

    testWidgets('Today lets you choose which task to start with', (tester) async {
      final provider = _FakeProvider([_task('a', 'Write report'), _task('b', 'Call the bank'), _task('c', 'Pay rent')]);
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
      double y(String s) => tester.getTopLeft(find.text(s)).dy;
      expect(y('Write report') < y('Call the bank'), isTrue);

      await settings.setStartHereTask('c');
      await tester.pump();
      expect(y('Pay rent') < y('Write report'), isTrue);

      await tester.tap(find.widgetWithText(TextButton, 'Start here').first);
      await tester.pump();
      expect(settings.startHereTaskId, isNot('c'));
      // It also opens the task in full.
      await tester.pumpAndSettle();
      expect(find.text('Do this now'), findsOneWidget);
      expect(find.text('Open and edit'), findsOneWidget);
      await tester.tap(find.text('Too big? Break it down'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Think of it like a recipe'), findsOneWidget);
      await settings.setStartHereTask(null);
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
      expect(find.text('Pick from my ideas'), findsOneWidget);
      expect(find.textContaining('Start focus'), findsNothing);
    });

    testWidgets('Today moves snoozed tasks to Later and back again after the time passes', (tester) async {
      final provider = _FakeProvider([_task('a', 'Write report'), _task('b', 'Call the bank'), _task('c', 'Pay rent')]);
      await settings.snoozeTask('b', DateTime.now().add(const Duration(hours: 2)));
      await settings.snoozeTask('c', DateTime.now().subtract(const Duration(minutes: 5))); // already due
      tester.view.physicalSize = const Size(420, 1400);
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

      expect(find.text('Start focus (2 tasks)'), findsOneWidget); // a + c; b is snoozed
      expect(find.text('Later'.toUpperCase()), findsOneWidget);
      expect(find.text('Bring back'), findsOneWidget);
      expect(find.text('Back again'), findsOneWidget); // c's snooze ran out

      // Tapping the label clears it, so it is not stuck on the task for ever.
      await tester.tap(find.text('Back again'));
      await tester.pump();
      expect(find.text('Back again'), findsNothing);
      expect(find.text('Cleared. It is a normal task again.'), findsOneWidget);
      expect(settings.isBackAgain('c'), isFalse);
    });
  });
}
