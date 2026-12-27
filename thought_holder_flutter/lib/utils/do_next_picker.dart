class DoNextPicker {
  static const String filterQuick = '5-20m';
  static const String filterLowEnergy = 'Low energy';
  static const String filterWaiting = 'Waiting';

  static bool isBlocked(Map<String, dynamic> t) {
    final state = (t['sort_state'] as String?)?.trim().toLowerCase();
    if (state == 'blocked') return true;
    final by = t['blocked_by_project_id']?.toString().trim();
    return by != null && by.isNotEmpty;
  }

  static bool isQuick(Map<String, dynamic> t) {
    final time = (t['time_val'] as String?)?.trim().toLowerCase() ?? 'medium';
    return time == 'quick' || time == 'medium'; // 5-20m proxy in existing model
  }

  static bool isLowEnergy(Map<String, dynamic> t) {
    final time = (t['time_val'] as String?)?.trim().toLowerCase() ?? 'medium';
    return time == 'quick';
  }

  static bool matchesFilter(Map<String, dynamic> t, String? filter) {
    switch (filter) {
      case filterQuick:
        return isQuick(t) && !isBlocked(t);
      case filterLowEnergy:
        return isLowEnergy(t) && !isBlocked(t);
      case filterWaiting:
        return isBlocked(t);
      default:
        return !isBlocked(t);
    }
  }

  static List<Map<String, dynamic>> apply(
    List<Map<String, dynamic>> tasks, {
    String? filter,
  }) {
    final out = tasks.where((t) => matchesFilter(t, filter)).toList();
    // Keep existing order (caller provides ranked/plan order).
    if (out.isNotEmpty) return out;
    // If filter is too strict, fall back to unblocked tasks when possible.
    if (filter == filterWaiting) return out;
    return tasks.where((t) => !isBlocked(t)).toList();
  }

  static String reason(Map<String, dynamic> t, {String? filter}) {
    if (isBlocked(t)) return 'Why this? Waiting on something else.';
    final time = (t['time_val'] as String?)?.trim().toLowerCase() ?? 'medium';
    final when = (t['when_val'] as String?)?.trim().toLowerCase() ?? 'soon';
    if (filter == filterLowEnergy || time == 'quick') {
      return 'Why this? Quick win, low energy.';
    }
    if (filter == filterQuick || time == 'medium') {
      return when == 'today'
          ? 'Why this? Small step, fits today.'
          : 'Why this? Small step you can finish soon.';
    }
    return when == 'today'
        ? 'Why this? Important for today.'
        : 'Why this? Good next step.';
  }
}
