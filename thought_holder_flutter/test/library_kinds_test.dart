import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/library/kinds.dart';
import 'package:thought_holder_flutter/utils/bucket_kind.dart';

void main() {
  test('kind enum is fixed and normalizes unknown to everyday', () {
    expect(LibraryKinds.all, ['project', 'everyday', 'idea', 'reference', 'archive']);
    expect(LibraryKinds.normalize('PROJECT'), 'project');
    expect(LibraryKinds.normalize('nope'), 'everyday');
    expect(LibraryKinds.normalize(null), 'everyday');
  });

  test('default bucket names are per kind and stable', () {
    expect(LibraryKinds.defaultBucketName('project'), 'Unfiled Project');
    expect(LibraryKinds.defaultBucketName('everyday'), 'Unfiled Everyday');
    expect(LibraryKinds.defaultBucketName('idea'), 'Unfiled Idea');
    expect(LibraryKinds.defaultBucketName('reference'), 'Unfiled Reference');
    expect(LibraryKinds.defaultBucketName('archive'), 'Unfiled Archive');
  });

  test('archive/today/now visibility rules', () {
    expect(LibraryKinds.isArchive('archive'), isTrue);
    expect(LibraryKinds.isArchive('idea'), isFalse);
    expect(LibraryKinds.showsInToday('project'), isTrue);
    expect(LibraryKinds.showsInToday('everyday'), isTrue);
    expect(LibraryKinds.showsInToday('idea'), isFalse);
    expect(LibraryKinds.showsInToday('reference'), isFalse);
    expect(LibraryKinds.showsInToday('archive'), isFalse);
    expect(LibraryKinds.showsInNow('everyday'), isTrue);
    expect(LibraryKinds.showsInNow('project'), isFalse);
  });

  test('bucket name guess stays conservative for project', () {
    expect(BucketKinds.guessForName('final year project'), 'project');
    expect(BucketKinds.guessForName('church'), 'everyday');
    expect(BucketKinds.guessForName('Personal'), 'everyday');
    expect(BucketKinds.guessForName("Others'"), 'everyday');
  });
}
