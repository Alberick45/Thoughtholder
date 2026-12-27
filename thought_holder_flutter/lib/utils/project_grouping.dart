class ProjectGrouping {
  static String projectKey(Map<String, dynamic> t) {
    final p = (t['project_id'] as String?)?.trim();
    if (p == null || p.isEmpty) return '';
    return p;
  }

  static String projectLabel(String key) => key.isEmpty ? 'No project' : key;

  /// Groups items by project_id, preserving input order within groups.
  /// Groups are ordered by first-seen project key; "No project" ('') goes last.
  static List<MapEntry<String, List<Map<String, dynamic>>>> groupByProject(
    List<Map<String, dynamic>> items,
  ) {
    final map = <String, List<Map<String, dynamic>>>{};
    final order = <String>[];
    for (final t in items) {
      final k = projectKey(t);
      if (!map.containsKey(k)) {
        map[k] = <Map<String, dynamic>>[];
        order.add(k);
      }
      map[k]!.add(t);
    }
    order.sort((a, b) {
      if (a.isEmpty && b.isEmpty) return 0;
      if (a.isEmpty) return 1;
      if (b.isEmpty) return -1;
      return a.toLowerCase().compareTo(b.toLowerCase());
    });
    return [for (final k in order) MapEntry(k, map[k]!)];
  }

  static String? waitingOnLabel(Map<String, dynamic> t, Map<String, Map<String, dynamic>> byId) {
    final blockedBy = t['blocked_by_project_id']?.toString().trim();
    final state = (t['sort_state'] as String?)?.trim().toLowerCase();
    if ((state != 'blocked') && (blockedBy == null || blockedBy.isEmpty)) return null;
    if (blockedBy == null || blockedBy.isEmpty) return 'Waiting on something';
    final other = byId[blockedBy];
    if (other == null) return 'Waiting on another item';
    final title = (other['title'] as String?)?.trim();
    if (title != null && title.isNotEmpty) return 'Waiting on: $title';
    final content = (other['content'] as String?)?.trim() ?? '';
    if (content.isEmpty) return 'Waiting on another item';
    final short = content.length > 40 ? '${content.substring(0, 40).trim()}?' : content;
    return 'Waiting on: $short';
  }
}
