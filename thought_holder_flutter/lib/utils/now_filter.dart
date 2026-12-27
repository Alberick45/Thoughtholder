class NowFilter {
  static const durations = [5, 15, 30, 60];

  static int? minutesFor(dynamic t) {
    final v = (t is Map ? t['time_val'] : null)?.toString().toLowerCase().trim() ?? 'medium';
    switch (v) {
      case 'quick':
        return 5;
      case 'medium':
        return 20;
      case 'long':
        return 60;
      default:
        return null;
    }
  }

  static bool matchesWhere(Map<String, dynamic> t, String where) {
    if (where == 'all') return true;
    final w = (t['where_val'] as String?)?.trim().toLowerCase() ?? 'unset';
    return w == where;
  }

  static bool matchesDuration(Map<String, dynamic> t, int? maxMinutes) {
    if (maxMinutes == null) return true;
    final m = minutesFor(t);
    if (m == null) return maxMinutes >= 20; // unknown -> show under 20/30/60, not 5
    return m <= maxMinutes;
  }

  static bool isBlocked(Map<String, dynamic> t) {
    final state = (t['sort_state'] as String?)?.trim().toLowerCase();
    if (state == 'blocked') return true;
    final by = t['blocked_by_project_id']?.toString().trim();
    return by != null && by.isNotEmpty;
  }

  static List<Map<String, dynamic>> apply(
    List<Map<String, dynamic>> items, {
    required String where,
    int? maxMinutes,
  }) {
    return items.where((t) {
      if (isBlocked(t)) return false;
      if (!matchesWhere(t, where)) return false;
      if (!matchesDuration(t, maxMinutes)) return false;
      return true;
    }).toList();
  }
}
