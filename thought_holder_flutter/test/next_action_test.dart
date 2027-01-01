import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:thought_holder_flutter/direction/direction_screen.dart';
import 'package:thought_holder_flutter/settings_service.dart';
import 'package:thought_holder_flutter/thought_provider.dart';
import 'package:thought_holder_flutter/app_theme.dart';
import 'package:thought_holder_flutter/utils/next_action.dart';
import 'package:thought_holder_flutter/utils/task_completion.dart';
import 'package:thought_holder_flutter/widgets/goal_nudge.dart';
import 'package:thought_holder_flutter/widgets/mini_next.dart';
import 'package:thought_holder_flutter/weekly_checkin_screen.dart';

Map<String, dynamic> _t(String id, String bucket, {int made = 0, String when = 'Soon', int done = 0, String? state}) =>
    {'id': id, 'content': id, 'bucket': bucket, 'created_at': made, 'when_val': when, 'done': done, 'sort_state': state};

class _Fake extends ThoughtProvider {
  final List<Map<String, dynamic>> made = [];
  final List<Map<String, dynamic>> steps = [];

  @override
  List<Map<String, dynamic>> get thoughts => steps;
  @override
  List<Map<String, dynamic>> get mainThoughts => const [];
  @override
  List<Map<String, dynamic>> get buckets => made;
  @override
  Future<String> addBucket(String name, {String icon = 'folder', String kind = 'everyday'}) async {
    made.add({'name': name, 'kind': kind});
    return name;
  }

  @override
  Future<Map<String, dynamic>> addThought(
    String content,
    String type, {
    String tags = '',
    String? bucket,
    String? recurrence,
    int? reminderAt,
    int? dueAt,
    String? actionText,
    String? measureText,
    int? deadlineAt,
    String? triggerText,
    String? intentType,
    double? intentConfidence,
    String? subStepsJson,
    int? nextSubStepIndex,
    int? goalTarget,
    String? goalUnit,
  }) async {
    final t = _t(content, bucket ?? '', made: steps.length);
    steps.add(t);
    notifyListeners();
    return t;
  }
}

/// Keeps the answers in memory: a widget test cannot wait on disk writes.
class _Settings extends SettingsService {
  @override
  Map<String, List<int>> get todayMarks => const {};
  @override
  Set<String>? get goalChoice => null;
  String want = '', future = '';
  int checked = 0;
  @override
  String get lifeWant => want;
  @override
  String get lifeFuture => future;
  @override
  int get lastCheckinAt => checked;
  String frequency = 'off';
  List<String> times = ['08:00', '14:00'];
  @override
  String get startHereFrequency => frequency;
  @override
  List<String> get startHereTimes => times;
  @override
  Future<void> setStartHereFrequency(String value) async => frequency = value;
  @override
  Future<void> setStartHereTimes(List<String> value) async => times = value;
  @override
  Future<void> dismissDirection() async {}
  @override
  bool isSnoozed(Object? id, {DateTime? now}) => false;
  @override
  String? get startHereTaskId => null;
  @override
  bool get cheekyLines => true;
  @override
  String get theme => 'dark';
  @override
  Future<void> setDirection({required String want, required String future}) async {
    this.want = want;
    this.future = future;
    notifyListeners();
  }
}

void main() {
  testWidgets('the small window offers one task and can be closed', (tester) async {
    final provider = _Fake()
      ..made.add({'name': 'Health', 'kind': 'project'})
      ..steps.add(_t('Walk ten minutes', 'Health'));
    var closed = false;
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsService>.value(value: _Settings()),
        ChangeNotifierProvider<ThoughtProvider>.value(value: provider),
      ],
      child: MaterialApp(home: MiniNext(onClose: () => closed = true, onOpenApp: () {})),
    ));
    expect(find.text('Walk ten minutes'), findsOneWidget);
    expect(find.text('Part of: Health'), findsOneWidget);
    await tester.tap(find.byKey(const Key('mini_close')));
    expect(closed, isTrue);
  });

  testWidgets('a message from the app behind never breaks the small window', (tester) async {
    final mini = ValueNotifier(false);
    final provider = _Fake()
      ..made.add({'name': 'Health', 'kind': 'project'})
      ..steps.add(_t('Walk ten minutes', 'Health'));
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsService>.value(value: _Settings()),
        ChangeNotifierProvider<ThoughtProvider>.value(value: provider),
      ],
      child: MaterialApp(
        builder: (context, child) => ValueListenableBuilder<bool>(
          valueListenable: mini,
          builder: (_, on, app) => Stack(children: [
            app!,
            if (on) Positioned.fill(child: MiniNext(onClose: () {}, onOpenApp: () {})),
          ]),
          child: child,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => ScaffoldMessenger.of(context)
                  .showSnackBar(const SnackBar(content: Text('hello'), showCloseIcon: true)),
              child: const Text('say'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('say'));
    await tester.pumpAndSettle();
    mini.value = true;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Walk ten minutes'), findsOneWidget);
  });

  testWidgets('after finishing a step, or with none, the goal asks what is next', (tester) async {
    final provider = _Fake()
      ..made.add({'name': 'Health', 'kind': 'project'})
      ..steps.add(_t('Walk ten minutes', 'Health'));
    Widget app() => MultiProvider(
          providers: [
            ChangeNotifierProvider<SettingsService>.value(value: _Settings()),
            ChangeNotifierProvider<ThoughtProvider>.value(value: provider),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Consumer<ThoughtProvider>(
                builder: (_, p, __) => GoalNudge(
                    colors: AppColors.of('dark'), thoughts: p.thoughts, buckets: p.buckets, isSnoozed: (_) => false),
              ),
            ),
          ),
        );
    addTearDown(() => justFinishedIn.value = null);
    justFinishedIn.value = 'Health';
    await tester.pumpWidget(app());
    expect(find.text("Done. What's next for Health?"), findsOneWidget);

    justFinishedIn.value = null;
    provider.steps.clear();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app());
    expect(find.text('What is the next move for Health?'), findsOneWidget);
    await tester.tap(find.text('Add a step'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('checkin_step_field')), 'Stretch');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(provider.steps.single['content'], 'Stretch');
    expect(find.text('What is the next move for Health?'), findsNothing);
  });

  late _Settings settings;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    Hive.init((await Directory.systemTemp.createTemp('th_next_')).path);
    settings = _Settings();
    await settings.init();
  });

  test('one open step per active project, today first; never ideas or blocked', () {
    final buckets = [
      {'name': 'Business', 'kind': 'project'},
      {'name': 'Fitness', 'kind': 'project', 'status': 'paused'},
      {'name': 'Unfiled Idea', 'kind': 'idea'},
    ];
    final thoughts = [
      _t('old', 'Business', made: 1),
      _t('today', 'Business', made: 5, when: 'Today'),
      _t('finished', 'Business', done: 1),
      _t('stuck', 'Business', when: 'Today', state: 'blocked'),
      _t('run', 'Fitness'),
      _t('someday', 'Unfiled Idea'),
    ];
    expect([for (final t in projectNextSteps(thoughts, buckets)) t['id']], ['today']);
    expect([for (final t in projectNextSteps(thoughts, buckets, isSnoozed: (id) => id == 'today')) t['id']], ['old']);
    expect(isSuggestable(thoughts.last, buckets), isFalse);
    expect(isSuggestable(thoughts.first, buckets), isTrue);
  });

  Future<void> show(WidgetTester tester, _Fake provider, Widget home) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThoughtProvider>.value(value: provider),
        ChangeNotifierProvider<SettingsService>.value(value: settings),
      ],
      child: MaterialApp(home: home),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('Setup turns a goal into a project and ends with its first step', (tester) async {
    final provider = _Fake();
    await show(tester, provider, const DirectionScreen());
    Future<void> next() async {
      await tester.tap(find.byKey(const Key('direction_next')));
      await tester.pumpAndSettle();
    }

    await next();
    await tester.enterText(find.byKey(const Key('direction_want')), 'be free with my time');
    await next();
    await next(); // the long-term question is skipped
    await tester.enterText(find.byKey(const Key('direction_goal_0')), 'Start a business');
    await next();
    await tester.enterText(find.byKey(const Key('direction_step_0')), 'Ask one person what they would pay for');
    await next();

    expect(settings.lifeWant, 'be free with my time');
    expect(provider.made.single, {'name': 'Start a business', 'kind': 'project'});
    expect(provider.steps.single['bucket'], 'Start a business');
    expect(find.text('Do this next'), findsOneWidget);
    expect(find.text('Ask one person what they would pay for'), findsOneWidget);

    await tester.tap(find.byKey(const Key('direction_remind')));
    await tester.pumpAndSettle();
    expect([settings.frequency, settings.times], ['once', ['09:00', '14:00']]);
  });

  testWidgets('Check-in shows what you want, each goal and its next step', (tester) async {
    settings.want = 'be free with my time';
    final provider = _Fake()
      ..made.add({'name': 'Start a business', 'kind': 'project'})
      ..steps.add(_t('ask one person', 'Start a business'));
    await show(tester, provider, const WeeklyCheckinScreen());
    expect(find.text('be free with my time'), findsOneWidget);
    expect(find.text('Next: ask one person'), findsOneWidget);
    expect(checkinDue(settings, DateTime.now()), isTrue);
    expect(checkinDue(settings..checked = DateTime.now().millisecondsSinceEpoch, DateTime.now()), isFalse);
  });
}
