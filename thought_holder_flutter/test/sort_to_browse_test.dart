import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:thought_holder_flutter/database_helper.dart';
import 'package:thought_holder_flutter/library/browse_rules.dart';
import 'package:thought_holder_flutter/library/kinds.dart';
import 'package:thought_holder_flutter/thought_provider.dart';

/// Real provider and real database: sorting moves an idea from Inbox to Browse.
void main() {
  test('each kind takes the idea out of the Inbox and into Browse', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final dir = await Directory.systemTemp.createTemp('th_flow_');
    DatabaseHelper.debugDbDirOverride = dir.path;

    final provider = ThoughtProvider();
    await provider.loadAll();

    for (final kind in LibraryKinds.all) {
      final idea = await provider.addThought('an idea for $kind', 'thought');
      final id = idea['id'];
      expect(provider.unsortedThoughts.any((t) => t['id'] == id), isTrue);

      await provider.fileThought(id as String, await LibraryKinds.ensureUnfiledBucket(provider, kind));

      expect(provider.unsortedThoughts.any((t) => t['id'] == id), isFalse, reason: '$kind still in Inbox');
      final kinds = kindsByBucket(provider.buckets);
      bool inBrowse(String? chip) => browseThoughts(provider.thoughts, kinds, BrowseFilter(kind: chip)).any((t) => t['id'] == id);
      expect(inBrowse(kind), isTrue, reason: '$kind missing from its filter');
      // Archive is put away: it shows only when the Archive filter is chosen.
      expect(inBrowse(null), kind != LibraryKinds.archive, reason: '$kind under All');

      // Tags are saved in the real database too.
      await provider.setTags(id, '#work');
      expect(provider.thoughts.firstWhere((t) => t['id'] == id)['tags'], '#work');

      // So are time and energy, and they survive beside the tag.
      await provider.setEffort(id, 'Twenty');
      await provider.setTags(id, '#work,#energy-low');
      final saved = provider.thoughts.firstWhere((t) => t['id'] == id);
      expect([saved['time_val'], saved['tags']], ['Twenty', '#work,#energy-low']);
    }
  }, timeout: const Timeout(Duration(minutes: 2)));
}
