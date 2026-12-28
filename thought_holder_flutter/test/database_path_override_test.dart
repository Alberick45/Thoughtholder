
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:thought_holder_flutter/database_helper.dart';

void main() {
  test('THOUGHTHOLDER_DB_DIR/debugDbDirOverride redirects database path', () async {
    final dir = await Directory.systemTemp.createTemp('th_db_override_');
    addTearDown(() async {
      DatabaseHelper.debugDbDirOverride = null;
      if (await dir.exists()) await dir.delete(recursive: true);
    });

    DatabaseHelper.debugDbDirOverride = dir.path;
    final path = await DatabaseHelper.instance.getDatabasePath('thoughts.db');

    expect(path, join(dir.path, 'thoughts.db'));
    expect(await dir.exists(), isTrue);
  });
}
