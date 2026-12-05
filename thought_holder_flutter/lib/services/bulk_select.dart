/// Choosing several ideas at once (move or trash them together).
/// Pure logic: no UI, no storage, so it is easy to test and to undo.
class BulkSelection {
  final Set<String> ids;
  const BulkSelection([this.ids = const {}]);

  int get count => ids.length;
  bool get isEmpty => ids.isEmpty;
  bool contains(String id) => ids.contains(id);

  BulkSelection toggle(String id) {
    final next = Set<String>.of(ids);
    if (!next.remove(id)) next.add(id);
    return BulkSelection(next);
  }

  /// Everything currently shown, added to what was already chosen.
  BulkSelection selectAll(Iterable<String> shownIds) => BulkSelection({...ids, ...shownIds});

  /// Drops ids that are no longer shown (filtered out, moved or deleted elsewhere),
  /// so an action never touches an idea the person cannot see.
  BulkSelection onlyVisible(Iterable<String> shownIds) {
    final shown = shownIds.toSet();
    return BulkSelection(ids.where(shown.contains).toSet());
  }

  /// "Select all" while everything shown is chosen means "clear".
  bool allSelected(Iterable<String> shownIds) {
    final shown = shownIds.toList();
    return shown.isNotEmpty && shown.every(ids.contains);
  }

  static const BulkSelection none = BulkSelection();
}

/// What each idea's bucket was before a bulk move, so Undo can put them back.
/// A null bucket means "was unsorted".
Map<String, String?> previousBuckets(List<Map<String, dynamic>> thoughts, Iterable<String> ids) {
  final want = ids.toSet();
  final out = <String, String?>{};
  for (final t in thoughts) {
    final id = t['id']?.toString();
    if (id != null && want.contains(id)) {
      final b = (t['bucket'] as String?)?.trim();
      out[id] = (b == null || b.isEmpty) ? null : b;
    }
  }
  return out;
}

/// One short line for the confirmation: "3 ideas moved to Work".
String bulkMovedMessage(int n, String bucket) => '$n ${n == 1 ? 'idea' : 'ideas'} moved to $bucket';

String bulkTrashedMessage(int n) => '$n ${n == 1 ? 'idea' : 'ideas'} moved to Trash';
