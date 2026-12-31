import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:provider/provider.dart';
import 'package:thought_holder_flutter/library/tidy_screen.dart';
import 'package:thought_holder_flutter/settings_service.dart';
import 'package:thought_holder_flutter/thought_provider.dart';

class _Fake extends ThoughtProvider {
  final List<String> returned = [];
  @override
  List<Map<String, dynamic>> getThoughtsForBucket(String name) =>
      name == 'Groceries' && returned.isEmpty ? [{'id': 'a'}, {'id': 'b'}] : [];
  @override
  int getIdeaCountForBucket(String name) => getThoughtsForBucket(name).length;
  @override
  Future<Future<void> Function()> returnToInbox(List<String> ids) async {
    returned.addAll(ids);
    notifyListeners();
    return () async {
      returned.clear();
      notifyListeners();
    };
  }
  final List<Map<String, dynamic>> _items;
  _Fake(this._items);
  @override
  List<Map<String, dynamic>> get buckets => _items;
  @override
  Future<void> setBucketKind(String name, String kind) async {
    final i = _items.indexWhere((b) => (b['name'] ?? '').toString() == name);
    if (i >= 0) _items[i] = {..._items[i], 'kind': kind};
    notifyListeners();
  }
}

void main() {
  late Directory tempDir;
  late SettingsService settings;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    tempDir = await Directory.systemTemp.createTemp('th_tidy_');
    Hive.init(tempDir.path);
    settings = SettingsService();
    await settings.init();
  });

  tearDownAll(() async {
    try { await Hive.close(); } catch (_) {}
    try { await tempDir.delete(recursive: true); } catch (_) {}
  });

  testWidgets('Tidy shows buckets and can set kind / undo', (tester) async {
    final provider = _Fake([
      {'name': 'church project', 'kind': 'project', 'type': 'normal'},
      {'name': 'Groceries', 'kind': 'everyday', 'type': 'normal'},
    ]);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThoughtProvider>.value(value: provider),
        ChangeNotifierProvider<SettingsService>.value(value: settings),
      ],
      child: MaterialApp(theme: ThemeData.dark(), home: const TidyBucketsScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Re-sort old buckets'), findsOneWidget);
    expect(find.text('church project'), findsOneWidget);
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('Set the rest to Everyday'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Idea').last);
    await tester.pumpAndSettle();
    expect((provider.buckets[1]['kind']), 'idea');

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect((provider.buckets[1]['kind']), 'everyday');
  });

  testWidgets('"Set the rest to Everyday" keeps the kinds chosen on this screen', (tester) async {
    final provider = _Fake([
      {'name': 'church', 'kind': 'project', 'type': 'normal'},
      {'name': 'Groceries', 'kind': 'everyday', 'type': 'normal'},
      {'name': 'Unfiled Idea', 'kind': 'idea', 'type': 'normal'},
    ]);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThoughtProvider>.value(value: provider),
        ChangeNotifierProvider<SettingsService>.value(value: settings),
      ],
      child: const MaterialApp(home: TidyBucketsScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Unfiled Idea'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Project').last); // Groceries
    await tester.pumpAndSettle();
    await tester.tap(find.text('Set the rest to Everyday'));
    await tester.pumpAndSettle();
    expect(find.text('Change 1 bucket to Everyday?'), findsOneWidget); // warns before dropping a label
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();

    expect(provider.buckets.map((b) => b['kind']), ['everyday', 'project', 'idea']);
  });

  testWidgets('a bucket can be sent back to the Inbox, with Undo', (tester) async {
    final provider = _Fake([
      {'name': 'Groceries', 'kind': 'everyday', 'type': 'normal'},
    ]);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThoughtProvider>.value(value: provider),
        ChangeNotifierProvider<SettingsService>.value(value: settings),
      ],
      child: const MaterialApp(home: TidyBucketsScreen()),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sort these 2 one by one'));
    await tester.pumpAndSettle();
    expect(provider.returned, ['a', 'b']);

    await tester.tap(find.widgetWithText(SnackBarAction, 'Undo'));
    await tester.pumpAndSettle();
    expect(provider.returned, isEmpty);
  });
}
