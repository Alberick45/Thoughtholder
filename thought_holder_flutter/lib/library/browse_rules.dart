import '../services/bucket_suggester.dart';
import '../utils/bucket_kind.dart';

/// Pure rules for the new Library: what Browse shows and which kind the Inbox
/// suggests. No UI and no storage.
enum LibraryStatus { todo, done }

class BrowseFilter {
  final String? kind; // null = every kind except Archive
  final String? where; // null = anywhere
  final String? bucket; // null = every bucket of the kind
  final LibraryStatus status;
  final String query;

  const BrowseFilter({
    this.kind,
    this.where,
    this.bucket,
    this.status = LibraryStatus.todo,
    this.query = '',
  });
}

/// Lower-cased bucket name -> kind.
Map<String, String> kindsByBucket(Iterable<Map<String, dynamic>> buckets) => {
      for (final b in buckets)
        (b['name'] ?? '').toString().trim().toLowerCase(): BucketKinds.normalize(b['kind']?.toString()),
    };

String bucketOf(Map<String, dynamic> t) => (t['bucket'] ?? '').toString().trim();

String kindOfThought(Map<String, dynamic> t, Map<String, String> kinds) =>
    BucketKinds.normalize(kinds[bucketOf(t).toLowerCase()]);

bool _flag(dynamic v) => v == 1 || v == true;
bool isThoughtDone(Map<String, dynamic> t) => _flag(t['done']) || t['status'] == 'completed';
bool isThoughtTrashed(Map<String, dynamic> t) => _flag(t['trashed']) || t['status'] == 'vaulted_trash';

/// Sorted ideas that pass [filter], newest first. Ideas still in the Inbox are
/// left out; finished ideas without a bucket stay findable under Done.
List<Map<String, dynamic>> browseThoughts(
  Iterable<Map<String, dynamic>> thoughts,
  Map<String, String> kinds,
  BrowseFilter filter,
) {
  final query = filter.query.trim().toLowerCase();
  final bucket = filter.bucket?.trim().toLowerCase();
  final out = thoughts.where((t) {
    if (isThoughtTrashed(t)) return false;
    final done = isThoughtDone(t);
    if (done != (filter.status == LibraryStatus.done)) return false;
    if (!done && bucketOf(t).isEmpty) return false;

    final kind = kindOfThought(t, kinds);
    if (filter.kind == null) {
      if (kind == BucketKinds.archive) return false;
    } else if (kind != filter.kind) {
      return false;
    }
    if (bucket != null && bucketOf(t).toLowerCase() != bucket) return false;
    if (filter.where != null && (t['where_val'] ?? 'unset') != filter.where) return false;
    if (query.isNotEmpty) {
      final text = '${t['title'] ?? ''} ${t['content'] ?? ''} ${bucketOf(t)}'.toLowerCase();
      if (!text.contains(query)) return false;
    }
    return true;
  }).toList();
  int created(Map<String, dynamic> t) => (t['created_at'] as num?)?.toInt() ?? 0;
  out.sort((a, b) => created(b).compareTo(created(a)));
  return out;
}

/// The kind of the existing bucket that best matches [text], or null when
/// nothing is convincing (better no highlight than a wrong one).
String? suggestKind({
  required String text,
  required Iterable<Map<String, dynamic>> buckets,
  required Iterable<Map<String, dynamic>> thoughts,
}) {
  final matches = BucketSuggester.suggest(
    text: text,
    buckets: [for (final b in buckets) (b['name'] ?? '').toString()],
    samples: BucketSuggester.samplesFrom(thoughts),
    max: 1,
  );
  if (matches.isEmpty || matches.first.score < 1) return null;
  return kindsByBucket(buckets)[matches.first.name.trim().toLowerCase()];
}
