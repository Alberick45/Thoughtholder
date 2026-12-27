import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:thought_holder_flutter/database_helper.dart';
import 'package:thought_holder_flutter/services/database_migration_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('v9 sort_state/blocked/subtasks persist and default safely', () async {
    final tempDir = await Directory.systemTemp.createTemp('th_m2_');
    final dbPath = '${tempDir.path}/test.db';
    final backupDir = '${tempDir.path}/backups';

    final db = await openDatabase(dbPath, version: 8, onCreate: (db, version) async {
      await db.execute('''
        CREATE TABLE thoughts (
          id TEXT PRIMARY KEY,
          thought_id TEXT NOT NULL,
          content TEXT NOT NULL,
          type TEXT NOT NULL,
          status TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at TEXT,
          updated_by TEXT,
          revision INTEGER DEFAULT 1,
          bucket TEXT,
          bucket_id TEXT,
          done INTEGER DEFAULT 0,
          trashed INTEGER DEFAULT 0
        )
      ''');
      await db.execute('CREATE TABLE buckets (name TEXT NOT NULL, icon TEXT DEFAULT "folder", created_at INTEGER NOT NULL, updated_at TEXT, updated_by TEXT, revision INTEGER DEFAULT 1)');
      await db.insert('thoughts', {
        'id': 't1', 'thought_id': 'LOG-1', 'content': 'A', 'type': 'thought', 'status': 'active', 'created_at': 1, 'bucket': 'Work',
      });
      await db.insert('thoughts', {
        'id': 't2', 'thought_id': 'LOG-2', 'content': 'B', 'type': 'thought', 'status': 'active', 'created_at': 2, 'bucket': null,
      });
    });

    await DatabaseMigrationService.instance.runMigrations(db, dbPath, backupDirectoryPath: backupDir);

    final rows = await db.query('thoughts', orderBy: 'id ASC');
    final t1 = rows.firstWhere((r) => r['id'] == 't1');
    final t2 = rows.firstWhere((r) => r['id'] == 't2');
    expect(t1['project_id'], isNull);
    expect(t1['sort_state'], 'unsorted'); // existing rows get safe default
    expect(t1['blocked_by_project_id'], isNull);
    expect(t1['subtasks_json'], '[]');
    expect(t2['sort_state'], 'unsorted');

    await db.update('thoughts', {
      'sort_state': 'blocked',
      'blocked_by_project_id': 't2',
      'subtasks_json': '[{"id":"s1","text":"step","done":false}]',
      'project_id': 'p1',
    }, where: 'id = ?', whereArgs: ['t1']);

    final t1b = (await db.query('thoughts', where: 'id = ?', whereArgs: ['t1'])).single;
    expect(t1b['sort_state'], 'blocked');
    expect(t1b['blocked_by_project_id'], 't2');
    expect(t1b['project_id'], 'p1');
    expect(t1b['subtasks_json'], contains('step'));

    // unsort clears blocked_by_project_id via migration-safe SQL contract
    await db.rawUpdate("UPDATE thoughts SET bucket=NULL, bucket_id=NULL, sort_state='unsorted', blocked_by_project_id=NULL WHERE id='t1'");
    final t1c = (await db.query('thoughts', where: 'id = ?', whereArgs: ['t1'])).single;
    expect(t1c['sort_state'], 'unsorted');
    expect(t1c['blocked_by_project_id'], isNull);

    await db.close();
    await tempDir.delete(recursive: true);
  });
}
