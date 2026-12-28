import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:thought_holder_flutter/background_recording_service.dart';
import 'package:thought_holder_flutter/navigation_service.dart';
import 'package:thought_holder_flutter/services/bucket_suggester.dart';
import 'package:thought_holder_flutter/settings_service.dart';
import 'package:thought_holder_flutter/stream_screen.dart';
import 'package:thought_holder_flutter/thought_provider.dart';

class _Fake extends ThoughtProvider {
  final List<Map<String, dynamic>> items;
  _Fake(this.items);

  @override
  List<Map<String, dynamic>> get thoughts => items;

  @override
  List<Map<String, dynamic>> get buckets => [
        {'name': 'Raw', 'icon': 'folder'},
        {'name': 'Groceries', 'icon': 'folder'},
        {'name': 'Work', 'icon': 'folder'},
      ];

  @override
  List<Map<String, dynamic>> get unsortedThoughts => items.where((t) => t['bucket'] == null).toList();

  @override
  int get unsortedCount => unsortedThoughts.length;

  @override
  int getIdeaCountForBucket(String name) => items.where((t) => t['bucket'] == name).length;
}

Map<String, dynamic> _t(String id, String text, {String? bucket}) => {
      'id': id,
      'thought_id': 'LOG-$id',
      'content': text,
      'title': text,
      'title_source': 'user',
      'bucket': bucket,
      'created_at': DateTime(2026, 1, 1).millisecondsSinceEpoch,
      'type': 'text',
      'status': 'active',
      'done': 0,
      'trashed': 0,
    };

void main() {
  group('BucketSuggester.samplesFrom', () {
    test('groups by bucket, skips unsorted and trashed, caps per bucket', () {
      final s = BucketSuggester.samplesFrom([
        _t('1', 'milk', bucket: 'Groceries'),
        _t('2', 'eggs', bucket: 'Groceries'),
        _t('3', 'loose thought'),
        {..._t('4', 'old thing', bucket: 'Work'), 'trashed': 1},
      ], perBucket: 1);
      expect(s.keys, ['Groceries']);
      expect(s['Groceries']!.length, 1);
    });
  });

  group('Sort view (Library > Sort > Unsorted)', () {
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
      tempDir = await Directory.systemTemp.createTemp('th_sortview_');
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

    Future<void> pump(WidgetTester tester, List<Map<String, dynamic>> items) async {
      tester.view.physicalSize = const Size(430, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final nav = NavigationNotifier()..goToStream(subTab: 'unsorted');
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsService>.value(value: settings),
          ChangeNotifierProvider<ThoughtProvider>.value(value: _Fake(items)),
          ChangeNotifierProvider<NavigationNotifier>.value(value: nav),
          ChangeNotifierProvider<BackgroundRecordingService>(create: (_) => BackgroundRecordingService()),
        ],
        child: const MaterialApp(home: Scaffold(body: StreamScreen())),
      ));
      await tester.pump();
    }

    testWidgets('is calm: no duplicate navigation, no wall of buttons', (tester) async {
      await pump(tester, [
        _t('1', 'buy milk and eggs'),
        _t('2', 'milk for the week', bucket: 'Groceries'),
        _t('3', 'eggs and bread', bucket: 'Groceries'),
        _t('4', 'weekly report', bucket: 'Work'),
      ]);
      // removed: redundant with the Library switch / noisy
      expect(find.textContaining('Back to Board'), findsNothing);
      expect(find.text('SORT VIEW'), findsNothing);
      expect(find.text('New ideas land here. File each one in a bucket.'), findsNothing);
      expect(find.text('Suggest buckets'), findsNothing); // tucked into the menu
      expect(find.text('Make it doable'), findsOneWidget); // one visible way in, as the user asked
      // present: one clear focus and the way to file it
      expect(find.text('Next up'), findsOneWidget);
      expect(find.text('Choose a bucket'), findsOneWidget);
      expect(find.byTooltip('More'), findsOneWidget);
    });

    testWidgets('offers a one-tap file button when one bucket is clearly right', (tester) async {
      await pump(tester, [
        _t('1', 'buy milk and eggs'),
        _t('2', 'milk for the week', bucket: 'Groceries'),
        _t('3', 'eggs and bread', bucket: 'Groceries'),
        _t('4', 'weekly report', bucket: 'Work'),
      ]);
      expect(find.text('File in Groceries'), findsOneWidget);
    });

    testWidgets('no quick-file button when nothing is a clear match', (tester) async {
      await pump(tester, [
        _t('1', 'zzz qqq'),
        _t('2', 'milk for the week', bucket: 'Groceries'),
        _t('4', 'weekly report', bucket: 'Work'),
      ]);
      expect(find.textContaining('File in '), findsNothing);
      expect(find.text('Choose a bucket'), findsOneWidget);
    });

    testWidgets('a big backlog shows a small, finishable goal and a calm count', (tester) async {
      final many = [for (var i = 0; i < 40; i++) _t('u$i', 'idea number $i')];
      await tester.runAsync(() => settings.setLabsEnabled(true)); // "Sort 5" is a game
      addTearDown(() => tester.runAsync(() => settings.setLabsEnabled(false)));
      await pump(tester, many);
      expect(find.text('39 more waiting. No rush, just this one.'), findsOneWidget);
      expect(find.text('Big pile? Sort just 5 and call it a win.'), findsOneWidget);
      expect(find.text('Sort 5'), findsOneWidget);
      expect(find.text('Unsorted (40)'), findsOneWidget);
    });

    testWidgets('with Labs off there is no Sort 5 card', (tester) async {
      await pump(tester, [for (var i = 0; i < 40; i++) _t('u$i', 'idea number $i')]);
      expect(find.text('Sort 5'), findsNothing);
      expect(find.text('Unsorted (40)'), findsOneWidget);
    });

    testWidgets('a small backlog does not show the big-pile card', (tester) async {
      await pump(tester, [for (var i = 0; i < 5; i++) _t('u$i', 'idea number $i')]);
      expect(find.text('Big pile? Sort just 5 and call it a win.'), findsNothing);
      expect(find.text('4 more waiting. No rush, just this one.'), findsOneWidget);
    });

    testWidgets('the unsorted count is capped at 99+ in the pill', (tester) async {
      final many = [for (var i = 0; i < 120; i++) _t('u$i', 'idea number $i')];
      await pump(tester, many);
      expect(find.text('Unsorted (99+)'), findsOneWidget);
    });

    testWidgets('"Choose a bucket" opens with best matches first, then all buckets', (tester) async {
      await pump(tester, [
        _t('1', 'buy milk and eggs'),
        _t('2', 'milk for the week', bucket: 'Groceries'),
        _t('3', 'eggs and bread', bucket: 'Groceries'),
        _t('4', 'weekly report', bucket: 'Work'),
      ]);
      await tester.tap(find.text('Choose a bucket'));
      await tester.pumpAndSettle();
      expect(find.text('BEST MATCHES'), findsOneWidget);
      expect(find.text('ALL BUCKETS'), findsOneWidget);
      // the matched bucket appears once, in best matches, not repeated below
      expect(find.text('Groceries'), findsOneWidget);
      expect(find.text('Work'), findsOneWidget);
    });
  });
}
