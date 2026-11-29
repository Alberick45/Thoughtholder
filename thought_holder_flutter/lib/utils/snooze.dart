/// "Come back to this later" without guilt: when a snoozed task returns.
enum SnoozeChoice { inOneHour, thisEvening, tomorrowMorning }

/// Evening snooze only makes sense before this hour.
const int kEveningCutoffHour = 17;
const int kEveningHour = 18;
const int kMorningHour = 9;

bool eveningAvailable(DateTime now) => now.hour < kEveningCutoffHour;

DateTime snoozeUntil(SnoozeChoice choice, DateTime now) {
  switch (choice) {
    case SnoozeChoice.inOneHour:
      return now.add(const Duration(hours: 1));
    case SnoozeChoice.thisEvening:
      if (!eveningAvailable(now)) return snoozeUntil(SnoozeChoice.tomorrowMorning, now);
      return DateTime(now.year, now.month, now.day, kEveningHour);
    case SnoozeChoice.tomorrowMorning:
      final t = now.add(const Duration(days: 1));
      return DateTime(t.year, t.month, t.day, kMorningHour);
  }
}

String snoozeLabel(DateTime until, DateTime now) {
  final h = until.hour;
  final m = until.minute.toString().padLeft(2, '0');
  final h12 = h % 12 == 0 ? 12 : h % 12;
  final ampm = h < 12 ? 'AM' : 'PM';
  final time = m == '00' ? '$h12 $ampm' : '$h12:$m $ampm';
  final sameDay = until.year == now.year && until.month == now.month && until.day == now.day;
  return sameDay ? time : 'tomorrow $time';
}
