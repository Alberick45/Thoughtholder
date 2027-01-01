import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:thought_holder_flutter/library/browse_rules.dart';
import 'package:thought_holder_flutter/library/browse_screen.dart';
import 'package:thought_holder_flutter/library/inbox_screen.dart';
import 'package:thought_holder_flutter/settings_service.dart';
import 'package:thought_holder_flutter/thought_provider.dart';

class _Fake extends ThoughtProvider {
  final List<Map<String, dynamic>> ideas;
  final List<Map<String, dynamic>> kindBuckets = [
    {'name': 'Thesis', 'kind': 'project'},
  ];
  final List<String> skipped = [];
  _Fake(this.ideas);

  @override
  List<Map<String, dynamic>> get thoughts => ideas;
  @override
  List<Map<String, dynamic>> get buckets => kindBuckets;
  @override
  List<Map<String, dynamic>> get unsortedThoughts {
    final list = ideas.where((t) => t['bucket'] == null).toList();
    list.sort((a, b) => (skipped.contains(a['id']) ? 1 : 0) - (skipped.contains(b['id']) ? 1 : 0));
    return list;
  }

  void _set(String id, Map<String, dynamic> changes) {
    final i = ideas.indexWhere((t) => t['id'] == id);
    ideas[i] = {...ideas[i], ...changes};
    notifyListeners();
  }

  @override
  Future<String> addBucket(String name, {String icon = 'folder', String kind = 'everyday'}) async {
    kindBuckets.add({'name': name, 'kind': kind});
    return name;
  }

  @override
  Future<void> fileThought(String id, String bucket) async => _set(id, {'bucket': bucket, 'due_at': null});
  @override
  Future<void> unfileThought(String id) async => _set(id, {'bucket': null});
  @override
  Future<void> moveToTrash(String id) async => _set(id, {'trashed': 1});
  @override
  Future<void> restoreFromTrash(String id) async => _set(id, {'trashed': 0});
  @override
  Future<void> setWhereVal(String id, String whereVal) async => _set(id, {'where_val': whereVal});
  @override
  Future<void> setDueDate(String id, DateTime? due) async => _set(id, {'due_at': due?.millisecondsSinceEpoch});
  @override
  bool isPinned(Map<String, dynamic> t) => false;
  @override
  Future<int> markDone(String id, bool done) async {
    _set(id, {'done': done ? 1 : 0});
    return 0;
  }

  @override
  Future<void> setTags(String id, String tags) async => _set(id, {'tags': tags});

  @override
  Future<void> setEffort(String id, String timeVal) async => _set(id, {'time_val': timeVal});

  @override
  void unskipThought(String id) {
    skipped.remove(id);
    notifyListeners();
  }

  @override
  void skipThoughtForSession(String id) {
    skipped.add(id);
    notifyListeners();
  }
}

Map<String, dynamic> _t(String id, String text, {String? bucket, String where = 'unset', int done = 0}) => {
      'id': id,
      'content': text,
      'title': text,
      'bucket': bucket,
      'where_val': where,
      'done': done,
      'trashed': 0,
      'created_at': int.parse(id),
    };

void main() {
  late Directory dir;
  late SettingsService settings;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'), (_) async => null);
    dir = await Directory.systemTemp.createTemp('th_newlib_');
    Hive.init(dir.path);
    settings = SettingsService();
    await settings.init();
  });

  tearDownAll(() async {
    try {
      await Hive.close();
      await dir.delete(recursive: true);
    } catch (_) {}
  });

  Future<void> show(WidgetTester tester, _Fake provider, Widget screen, {double width = 400}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThoughtProvider>.value(value: provider),
        ChangeNotifierProvider<SettingsService>.value(value: settings),
      ],
      child: MaterialApp(home: Scaffold(body: screen)),
    ));
    await tester.pumpAndSettle();
  }

  test('Browse filters combine and leave the Inbox out', () {
    final ideas = [
      _t('1', 'fix login', bucket: 'Thesis', where: 'laptop'),
      _t('2', 'ask lecturer', bucket: 'Thesis', where: 'out'),
      _t('3', 'not sorted yet'),
      _t('4', 'old', bucket: 'Attic'),
      _t('5', 'finished', bucket: 'Thesis', done: 1),
    ];
    final kinds = {'thesis': 'project', 'attic': 'archive'};
    List<String> ids(BrowseFilter f) => [for (final t in browseThoughts(ideas, kinds, f)) t['id'] as String];

    expect(ids(const BrowseFilter()), ['2', '1']);
    expect(ids(const BrowseFilter(kind: 'archive')), ['4']);
    expect(ids(const BrowseFilter(kind: 'project', where: 'laptop', query: 'LOGIN')), ['1']);
    expect(ids(const BrowseFilter(status: LibraryStatus.done)), ['5']);
  });

  testWidgets('Inbox: one tap files into the kind, keeps the due date, and Undo puts it back', (tester) async {
    final provider = _Fake([
      {..._t('1', 'write chapter'), 'due_at': 99},
    ]);
    await show(tester, provider, const InboxScreen());

    await tester.tap(find.byKey(const Key('inbox_kind_idea')));
    await tester.pumpAndSettle();
    expect(provider.ideas.single['bucket'], 'Unfiled Idea');
    expect(provider.ideas.single['due_at'], 99);
    expect(find.text('Inbox is clear.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('inbox_previous')));
    await tester.pumpAndSettle();
    expect(provider.ideas.single['bucket'], isNull);
  });

  testWidgets('Inbox: S skips and keys 1-5 file', (tester) async {
    final provider = _Fake([_t('1', 'first'), _t('2', 'second')]);
    await show(tester, provider, const InboxScreen());

    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.pumpAndSettle();
    expect(provider.skipped, ['1']);

    await tester.sendKeyEvent(LogicalKeyboardKey.digit4);
    await tester.pumpAndSettle();
    expect(provider.ideas[1]['bucket'], 'Unfiled Reference');
  });

  testWidgets('Inbox: Previous steps back through a filing and a skip', (tester) async {
    final provider = _Fake([_t('1', 'first'), _t('2', 'second')]);
    await show(tester, provider, const InboxScreen());

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('inbox_kind_everyday')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('inbox_previous')));
    await tester.pumpAndSettle();
    expect(provider.ideas[1]['bucket'], isNull);

    await tester.tap(find.byKey(const Key('inbox_previous')));
    await tester.pumpAndSettle();
    expect(provider.skipped, isEmpty);
    expect(find.text('first'), findsOneWidget);
  });

  testWidgets('Browse: ticking asks first, with no undo message', (tester) async {
    final provider = _Fake([_t('1', 'fix login', bucket: 'Thesis')]);
    await show(tester, provider, const BrowseScreen());

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(provider.ideas.single['done'], 0);

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('browse_done')));
    await tester.pumpAndSettle();
    expect(provider.ideas.single['done'], 1);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('Browse: the same tick can trash instead, with Undo', (tester) async {
    final provider = _Fake([_t('1', 'fix login', bucket: 'Thesis')]);
    await show(tester, provider, const BrowseScreen());

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('browse_trash')));
    await tester.pumpAndSettle();
    expect(provider.ideas.single['trashed'], 1);
    expect(provider.ideas.single['done'], 0);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(provider.ideas.single['trashed'], 0);
  });

  testWidgets('Inbox: tags go with the idea, beside its own markers', (tester) async {
    final provider = _Fake([
      {..._t('1', 'finish assignment'), 'tags': 'text-entry'},
    ]);
    await show(tester, provider, const InboxScreen());

    await tester.tap(find.byKey(const Key('inbox_details')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('detail_tag_school')));
    await tester.tap(find.byKey(const Key('detail_tag_personal')));
    await tester.tap(find.byKey(const Key('detail_done')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Personal · School · Edit'), findsOneWidget);
    await tester.tap(find.byKey(const Key('inbox_kind_project')));
    await tester.pumpAndSettle();
    expect(provider.ideas.single['tags'], 'text-entry,#personal,#school');
    expect(browseThoughts(provider.ideas, const {}, const BrowseFilter(tag: 'school')), hasLength(1));
    expect(browseThoughts(provider.ideas, const {}, const BrowseFilter(tag: 'work')), isEmpty);
  });

  testWidgets('Inbox: a tag stays after Skip and Previous, and a short phone fits', (tester) async {
    final provider = _Fake([_t('1', 'a fairly long thought ' * 12), _t('2', 'second')]);
    await show(tester, provider, const InboxScreen());
    tester.view.physicalSize = const Size(360, 600);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('inbox_details')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('detail_tag_work')));
    await tester.tap(find.byKey(const Key('detail_done')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('inbox_previous')));
    await tester.pumpAndSettle();

    expect(provider.ideas.first['bucket'], isNull); // a tag alone does not file it
    expect(find.textContaining('Work · Edit'), findsOneWidget);
  });

  testWidgets('Old "don\'t know" values load as unselected and nothing is rewritten', (tester) async {
    final provider = _Fake([
      {..._t('1', 'old idea'), 'time_val': 'Medium', 'tags': 'text-entry'},
    ]);
    await show(tester, provider, const InboxScreen());
    expect(find.text('+ Add details'), findsOneWidget);
    await tester.tap(find.byKey(const Key('inbox_details')));
    await tester.pumpAndSettle();
    expect(find.text("Don't know"), findsNothing);
    for (final key in ['time_Quick', 'time_Twenty', 'time_Long', 'energy_low', 'energy_high']) {
      expect(tester.widget<ChoiceChip>(find.byKey(Key(key))).selected, isFalse, reason: key);
    }
    expect(provider.ideas.single['time_val'], 'Medium');

    // Tap once to choose, again to unset.
    await tester.tap(find.byKey(const Key('time_Quick')));
    await tester.pumpAndSettle();
    expect(provider.ideas.single['time_val'], 'Quick');
    await tester.tap(find.byKey(const Key('time_Quick')));
    await tester.pumpAndSettle();
    expect(provider.ideas.single['time_val'], 'Medium');
    expect(provider.ideas.single['tags'], 'text-entry');
  });

  testWidgets('Inbox: the message after filing has an Undo', (tester) async {
    final provider = _Fake([_t('1', 'first'), _t('2', 'second')]);
    await show(tester, provider, const InboxScreen());
    await tester.tap(find.byKey(const Key('inbox_kind_project')));
    await tester.pumpAndSettle();
    expect(find.text('Note moved to Project'), findsOneWidget);
    await tester.tap(find.byKey(const Key('inbox_undo')));
    await tester.pumpAndSettle();
    expect(provider.ideas.first['bucket'], isNull);
    expect(find.text('Note moved to Project'), findsNothing);
  });

  testWidgets('Browse: filters combine, are counted, and a chip removes one', (tester) async {
    final provider = _Fake([
      {..._t('1', 'both', bucket: 'Thesis', where: 'out'), 'tags': '#work'},
      _t('2', 'only out', bucket: 'Thesis', where: 'out'),
      _t('3', 'neither', bucket: 'Thesis'),
    ]);
    await show(tester, provider, const BrowseScreen());
    await tester.tap(find.byKey(const Key('browse_filters')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('filter_where_out')));
    await tester.tap(find.byKey(const Key('filter_tag_work')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show 1 note'));
    await tester.pumpAndSettle();
    expect(find.text('Filters 2'), findsOneWidget);
    expect(find.text('only out'), findsNothing);

    await tester.tap(find.byKey(const Key('active_tag')));
    await tester.pumpAndSettle();
    expect(find.text('only out'), findsOneWidget);
    expect(find.text('neither'), findsNothing);
    expect(find.text('Filters 1'), findsOneWidget);
    expect(find.textContaining("don't know"), findsNothing);
  });

  for (final width in [390.0, 1280.0]) {
    testWidgets('Panels open without overflow at ${width.toInt()} px with large text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.8;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final provider = _Fake([_t('1', 'a very long note ' * 60), _t('2', 'fix login', bucket: 'Thesis')]);
      final wide = width >= 840;

      await show(tester, provider, const InboxScreen(), width: width);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const Key('inbox_details')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('side_panel')), wide ? findsOneWidget : findsNothing);
      expect(find.byType(BottomSheet), wide ? findsNothing : findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await show(tester, provider, const BrowseScreen(), width: width);
      await tester.tap(find.text('fix login'));
      await tester.pumpAndSettle();
      expect(find.text('Open full page'), findsOneWidget);
      expect(find.byKey(const Key('side_panel')), wide ? findsOneWidget : findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  for (final width in [400.0, 700.0, 1100.0]) {
    testWidgets('Inbox and Browse fit at ${width.toInt()} px', (tester) async {
      final ideas = [_t('1', 'a fairly long thought ' * 6), _t('2', 'fix login', bucket: 'Thesis', where: 'laptop')];
      await show(tester, _Fake(ideas), const InboxScreen(), width: width);
      expect(tester.takeException(), isNull);
      await show(tester, _Fake(ideas), const BrowseScreen(), width: width);
      expect(tester.takeException(), isNull);
      expect(find.text('fix login'), findsOneWidget);
    });
  }
}
