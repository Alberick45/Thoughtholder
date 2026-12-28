import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:thought_holder_flutter/database_helper.dart';
import 'package:thought_holder_flutter/services/thought_bundle_service.dart';
import 'package:thought_holder_flutter/thought_provider.dart';

/// Save a backup, lose everything, import it: the sorting work must come back.
void main() {
  test('a bundle restores tags, where, pins, steps, dates and kinds', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final dir = await Directory.systemTemp.createTemp('th_backup_');
    DatabaseHelper.debugDbDirOverride = dir.path;
    Hive.init(dir.path);

    final provider = ThoughtProvider();
    await provider.loadAll();
    await provider.addBucket('Thesis', kind: 'project');
    final idea = await provider.addThought('write chapter', 'thought', bucket: 'Thesis');
    final db = await DatabaseHelper.instance.database;

    const saved = <String, Object>{
      'tags': '#school', 'where_val': 'laptop', 'subtasks_json': '[{"id":"s"}]',
      'is_pinned': 1, 'board_position': 2, 'pinned_at': 50, 'due_at': 70,
      'action_text': 'open the document', 'sub_steps': '["a"]', 'next_sub_step_index': 1,
    };
    await db.update('thoughts', {...saved, 'tags': 'voice-pending-groq:C:/private/a.m4a,#school'},
        where: 'id = ?', whereArgs: [idea['id']]);

    final bundle = await ThoughtBundleService.instance.createBundleString(db: db);
    expect(bundle.contains('private'), isFalse); // no local paths in the file
    final file = File('${dir.path}/b.thoughtbundle');
    await file.writeAsString(bundle);

    await db.delete('thoughts');
    await db.delete('buckets', where: 'name = ?', whereArgs: ['Thesis']);

    final analysis = await ThoughtBundleService.instance.previewImport(file: file, db: db);
    await ThoughtBundleService.instance.applyImport(analysis: analysis, db: db, customBackupDir: dir.path);

    final row = (await db.query('thoughts')).single;
    for (final e in saved.entries) {
      expect(row[e.key], e.value, reason: e.key);
    }
    expect(row['bucket'], 'Thesis');
    expect(row['sort_state'], 'filed');
    final bucket = (await db.query('buckets', where: 'name = ?', whereArgs: ['Thesis'])).single;
    expect(bucket['kind'], 'project');
  }, timeout: const Timeout(Duration(minutes: 2)));
}
