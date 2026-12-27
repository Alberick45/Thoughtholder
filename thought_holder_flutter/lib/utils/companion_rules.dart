class CompanionRules {
  static const briefingHour = 9;
  static const checkinHour = 13;

  static bool shouldShowBriefing({
    required bool enabled,
    required DateTime now,
    required String lastDate,
    required int ignoredCount,
    required String ignoredDate,
  }) {
    final today = _dateKey(now);
    if (!enabled) return false;
    if (lastDate == today) return false;
    if (ignoredDate == today && ignoredCount >= 2) return false;
    return now.hour >= briefingHour;
  }

  static bool shouldShowCheckin({
    required bool enabled,
    required DateTime now,
    required String lastDate,
    required String briefingDate,
    required int ignoredCount,
    required String ignoredDate,
  }) {
    final today = _dateKey(now);
    if (!enabled) return false;
    if (lastDate == today) return false;
    if (briefingDate != today) return false; // only after briefing day context
    if (ignoredDate == today && ignoredCount >= 2) return false;
    return now.hour >= checkinHour;
  }

  static String _dateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
