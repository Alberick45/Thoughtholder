import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:thought_holder_flutter/database_helper.dart';
import 'package:thought_holder_flutter/thought_provider.dart';

/// Runs against a throwaway database in a temp folder, never the real one.
void main() {
  late Directory dir;
  late ThoughtProvider p;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    dir = await Directory.systemTemp.createTemp('th_bucket_');
    const MethodChannel('plugins.flutter.io/path_provider')
        .setMockMethodCallHandler((MethodCall c) async => dir.path);
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await DatabaseHelper.instance.close();
    p = ThoughtProvider();
    await p.addBucket('Work', icon: 'folder');
    await p.addBucket('Ideas', icon: 'folder');
  });

  tearDownAll(() async {
    await DatabaseHelper.instance.close();
    try {
      await dir.delete(recursive: true);
    } catch (_) {}
  });

  Future<String> newIdea(String text) async {
    final db = await DatabaseHelper.instance.database;
    final id = 'id_${text.hashCode}';
    await DatabaseHelper.instance.insertThought({
      'id': id,
      'thought_id': 'T-$id',
      'content': text,
      'type': 'idea',
      'status': 'active',
      'last_viewed_at': 0,
      'stale_score': 0,
      'title': text,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
    expect(await db.query('thoughts', where: 'id = ?', whereArgs: [id]), isNotEmpty);
    return id;
  }

  Future<Map<String, Object?>> row(String id) async {
    final db = await DatabaseHelper.instance.database;
    return (await db.query('thoughts', where: 'id = ?', whereArgs: [id])).first;
  }

  test('filing with different capitals uses the real bucket, so rename and delete still find it', () async {
    final id = await newIdea('write the report');
    await p.fileThought(id, 'work'); // typed in lowercase
    final r = await row(id);
    expect(r['bucket'], 'Work');
    expect(r['bucket_id'], isNotNull);

    expect(await p.renameBucket('Work', 'Job'), isTrue);
    expect((await row(id))['bucket'], 'Job');
  });

  test('rename refuses a name another bucket already has', () async {
    expect(await p.renameBucket('Job', 'ideas'), isFalse);
    expect(p.buckets.where((b) => (b['name'] as String).toLowerCase() == 'ideas').length, 1);
    expect(p.buckets.any((b) => b['name'] == 'Job'), isTrue);
    // a capitals-only change of its own name is fine
    expect(await p.renameBucket('Job', 'JOB'), isTrue);
    expect(await p.renameBucket('JOB', 'Job'), isTrue);
  });

  test('deleting a bucket can be undone with every idea back where it was', () async {
    final a = await newIdea('first');
    final b = await newIdea('second');
    await p.fileThought(a, 'Ideas');
    await p.fileThought(b, 'ideas');
    final undo = await p.deleteBucketWithUndo('IDEAS');
    expect(undo, isNotNull);
    expect((await row(a))['bucket'], isNull);
    expect((await row(b))['bucket'], isNull);
    expect(p.buckets.any((x) => x['name'] == 'Ideas'), isFalse);

    await undo!();
    expect((await row(a))['bucket'], 'Ideas');
    expect((await row(b))['bucket'], 'Ideas');
    expect(p.buckets.any((x) => x['name'] == 'Ideas'), isTrue);
  });

  test('system buckets cannot be deleted or renamed', () async {
    expect(await p.deleteBucketWithUndo('Main'), isNull);
    expect(await p.renameBucket('Main', 'Boss'), isFalse);
  });

  test('merging duplicates moves extra copies to Trash instead of erasing them', () async {
    final keep = await newIdea('same words');
    final dup = 'dup_same';
    await DatabaseHelper.instance.insertThought({
      'id': dup,
      'thought_id': 'T-dup',
      'content': 'same words',
      'type': 'idea',
      'status': 'active',
      'last_viewed_at': 0,
      'stale_score': 0,
      'title': 'same words',
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
    await p.mergeDuplicates(keep, [dup]);
    final r = await row(dup);
    expect(r['trashed'], 1);
  });

  test('renaming and deleting a bucket mark its ideas as changed so sync carries it', () async {
    await p.addBucket('Garden');
    final id = await newIdea('plant tomatoes');
    await p.fileThought(id, 'Garden');
    final before = (await row(id))['revision'] as int;
    await p.renameBucket('Garden', 'Yard');
    final afterRename = (await row(id))['revision'] as int;
    expect(afterRename, greaterThan(before));
    await p.deleteBucketWithUndo('Yard');
    expect((await row(id))['revision'] as int, greaterThan(afterRename));
  });
}
