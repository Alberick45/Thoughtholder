import '../thought_provider.dart';
import '../utils/bucket_kind.dart';

class LibraryKinds {
  static const all = BucketKinds.values;
  static const project = BucketKinds.project;
  static const everyday = BucketKinds.everyday;
  static const idea = BucketKinds.idea;
  static const reference = BucketKinds.reference;
  static const archive = BucketKinds.archive;

  static String normalize(String? v) => BucketKinds.normalize(v);
  static String label(String? v) => BucketKinds.label(v);
  static String singular(String? v) => BucketKinds.singular(v);

  static bool isArchive(String? v) => normalize(v) == archive;
  static bool showsInToday(String? v) => normalize(v) == project || normalize(v) == everyday;
  static bool showsInNow(String? v) => normalize(v) == everyday;

  static String defaultBucketName(String? kind) {
    return 'Unfiled ${singular(kind)}';
  }

  /// Lazily creates the default "Unfiled Kind" bucket for a kind.
  static Future<String> ensureUnfiledBucket(ThoughtProvider provider, String kind) async {
    final k = normalize(kind);
    final wanted = defaultBucketName(k);
    final existing = provider.buckets.where((b) {
      final name = (b['name'] ?? '').toString().trim().toLowerCase();
      return name == wanted.toLowerCase();
    }).toList();
    if (existing.isNotEmpty) {
      final name = (existing.first['name'] ?? wanted).toString();
      final existingKind = normalize((existing.first['kind'] ?? '').toString());
      if (existingKind != k) {
        await provider.setBucketKind(name, k);
      }
      return name;
    }
    return provider.addBucket(wanted, icon: 'folder', kind: k);
  }

  static bool isThoughtArchived(Map<String, dynamic> thought, Map<String, String> bucketKindsByName) {
    if ((thought['trashed'] as num?)?.toInt() == 1) return false;
    final bucket = (thought['bucket'] ?? '').toString().trim().toLowerCase();
    if (bucket.isEmpty) return false;
    final kind = normalize(bucketKindsByName[bucket]);
    return kind == archive;
  }

  static bool shouldShowInBrowse(
    Map<String, dynamic> thought, {
    required Map<String, String> bucketKindsByName,
    required bool includeArchive,
    required bool includeDone,
  }) {
    if ((thought['trashed'] as num?)?.toInt() == 1) return false;
    final done = (thought['done'] as num?)?.toInt() == 1;
    if (done && !includeDone) return false;
    final bucket = (thought['bucket'] ?? '').toString().trim().toLowerCase();
    final kind = bucket.isEmpty ? everyday : normalize(bucketKindsByName[bucket]);
    if (kind == archive && !includeArchive) return false;
    return true;
  }
}
