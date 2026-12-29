import '../services/bucket_suggester.dart';
import '../utils/bucket_kind.dart';
import 'thought_tags.dart';

/// Pure rules for the new Library: what Browse shows and which kind the Inbox
/// suggests. No UI and no storage.
enum LibraryStatus { todo, done }

class BrowseFilter {
  final String? kind; // null = every kind except Archive
  final String? where; // null = anywhere
  final String? tag; // null = any tag or none
  final LibraryStatus status;
  final String query;

  const BrowseFilter({
    this.kind,
    this.where,
    this.tag,
    this.status = LibraryStatus.todo,
    this.query = '',
  });

  /// A copy with some choices changed. Pass `() => null` to drop one.
  BrowseFilter copyWith({
    String? Function()? kind,
    String? Function()? where,
    String? Function()? tag,
    LibraryStatus? status,
    String? query,
  }) =>
      BrowseFilter(
        kind: kind == null ? this.kind : kind(),
        where: where == null ? this.where : where(),
        tag: tag == null ? this.tag : tag(),
        status: status ?? this.status,
        query: query ?? this.query,
      );

  /// How many choices from the Filters panel are on. "To do" is the normal view.
  int get activeCount =>
      (where == null ? 0 : 1) + (tag == null ? 0 : 1) + (status == LibraryStatus.todo ? 0 : 1);

  /// The same kind and search with the Filters panel cleared.
  BrowseFilter cleared() => BrowseFilter(kind: kind, query: query);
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
    if (filter.where != null && (t['where_val'] ?? 'unset') != filter.where) return false;
    if (filter.tag != null && !tagsOf(t['tags']).contains(filter.tag)) return false;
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
