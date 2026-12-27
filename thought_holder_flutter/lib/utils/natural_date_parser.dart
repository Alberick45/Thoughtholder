class NaturalDateParser {
  static final _weekdays = <String, int>{
    'mon': DateTime.monday,
    'monday': DateTime.monday,
    'tue': DateTime.tuesday,
    'tues': DateTime.tuesday,
    'tuesday': DateTime.tuesday,
    'wed': DateTime.wednesday,
    'wednesday': DateTime.wednesday,
    'thu': DateTime.thursday,
    'thur': DateTime.thursday,
    'thurs': DateTime.thursday,
    'thursday': DateTime.thursday,
    'fri': DateTime.friday,
    'friday': DateTime.friday,
    'sat': DateTime.saturday,
    'saturday': DateTime.saturday,
    'sun': DateTime.sunday,
    'sunday': DateTime.sunday,
  };

  /// Parses simple natural date phrases. Returns a DateTime (local) or null.
  /// Supported: today, tomorrow, tonight, next week, in N days/weeks,
  /// weekday names, `next <weekday>`. Time defaults to [defaultHour]:[defaultMinute].
  static DateTime? parse(
    String input, {
    DateTime? now,
    int defaultHour = 9,
    int defaultMinute = 0,
  }) {
    final n = now ?? DateTime.now();
    final raw = input.trim().toLowerCase();
    if (raw.isEmpty) return null;
    final s = raw.replaceAll(RegExp(r'\s+'), ' ');

    DateTime atDay(DateTime d, {int? hour, int? minute}) =>
        DateTime(d.year, d.month, d.day, hour ?? defaultHour, minute ?? defaultMinute);

    if (s == 'today') return atDay(n);
    if (s == 'tomorrow' || s == 'tmr' || s == 'tmrw') return atDay(n.add(const Duration(days: 1)));
    if (s == 'tonight') return atDay(n, hour: 18, minute: 0);
    if (s == 'next week') return atDay(n.add(const Duration(days: 7)));

    final inDays = RegExp(r'^in\s+(\d+)\s+days?$').firstMatch(s);
    if (inDays != null) return atDay(n.add(Duration(days: int.parse(inDays.group(1)!))));
    final inWeeks = RegExp(r'^in\s+(\d+)\s+weeks?$').firstMatch(s);
    if (inWeeks != null) return atDay(n.add(Duration(days: 7 * int.parse(inWeeks.group(1)!))));

    final nextWd = RegExp(r'^next\s+([a-z]+)$').firstMatch(s);
    if (nextWd != null) {
      final wd = _weekdays[nextWd.group(1)!];
      if (wd != null) return atDay(_nextWeekday(n, wd, forceNextWeek: true));
    }

    final wd = _weekdays[s];
    if (wd != null) return atDay(_nextWeekday(n, wd, forceNextWeek: false));

    // "this friday" / "on friday"
    final thisWd = RegExp(r'^(?:this|on)\s+([a-z]+)$').firstMatch(s);
    if (thisWd != null) {
      final w = _weekdays[thisWd.group(1)!];
      if (w != null) return atDay(_nextWeekday(n, w, forceNextWeek: false));
    }

    return null;
  }

  static DateTime _nextWeekday(DateTime now, int weekday, {required bool forceNextWeek}) {
    var delta = (weekday - now.weekday) % 7;
    if (delta == 0) delta = 7; // same weekday means next one
    if (forceNextWeek && delta < 7) {
      // "next Monday" when today is Tue => next week's Monday (>= 7 days away if needed)
      // if delta would be within this week, add 7 to push to next week.
      final daysAhead = (weekday - now.weekday);
      if (daysAhead > 0) delta = daysAhead + 7;
    }
    return DateTime(now.year, now.month, now.day).add(Duration(days: delta));
  }

  static String labelFor(DateTime d, {DateTime? now}) {
    final n = now ?? DateTime.now();
    final day = DateTime(d.year, d.month, d.day);
    final today = DateTime(n.year, n.month, n.day);
    final diff = day.difference(today).inDays;
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final wd = names[d.weekday - 1];
    final hm = '${d.hour % 12 == 0 ? 12 : d.hour % 12}:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
    if (diff == 0) return 'Today $hm';
    if (diff == 1) return 'Tomorrow $hm';
    if (diff > 1 && diff < 7) return '$wd $hm';
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} $hm';
  }
}
