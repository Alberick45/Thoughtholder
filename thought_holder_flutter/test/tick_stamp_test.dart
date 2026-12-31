import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:thought_holder_flutter/database_helper.dart';

/// Sync reads done_at to tell when a task was ticked or unticked.
/// Runs against a throwaway database in a temp folder, never the real one.
void main() {
  late Directory dir;
  final helper = DatabaseHelper.instance;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    dir = await Directory.systemTemp.createTemp('th_tick_');
    const MethodChannel('plugins.flutter.io/path_provider')
        .setMockMethodCallHandler((MethodCall c) async => dir.path);
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await helper.close();
    await helper.insertThought({
      'id': 't', 'thought_id': 'T-1', 'content': 'walk', 'type': 'idea', 'status': 'active',
      'last_viewed_at': 0, 'stale_score': 0, 'title': 'walk', 'created_at': 1,
    });
  });

  tearDownAll(() async {
    await helper.close();
    try {
      await dir.delete(recursive: true);
    } catch (_) {}
  });

  Future<int?> doneAt() async =>
      (await (await helper.database).query('thoughts', where: "id = 't'")).first['done_at'] as int?;

  test('a task never ticked gets no stamp', () async {
    await helper.updateThoughtDone('t', false);
    await helper.updateThoughtStatus('t', 'active');
    expect(await doneAt(), isNull);
  });

  test('unticking stamps the time as a negative, and doing it again keeps it', () async {
    await helper.updateThoughtDone('t', true);
    final ticked = (await doneAt())!;
    await helper.updateThoughtDone('t', false);
    final unticked = (await doneAt())!;
    expect(-unticked, greaterThanOrEqualTo(ticked));
    await helper.updateThoughtStatus('t', 'active');
    expect(await doneAt(), unticked);
  });

  test('a repeat coming back only undoes the tick it replaces', () async {
    await helper.updateThoughtStatus('t', 'completed');
    final ticked = (await doneAt())!;
    await helper.updateThoughtDone('t', false, repeatReset: true);
    expect(await doneAt(), -(ticked + 1));
  });
}
