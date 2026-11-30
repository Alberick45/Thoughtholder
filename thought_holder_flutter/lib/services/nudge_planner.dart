import 'nudge_messages.dart';

/// True when [now] falls inside quiet hours such as 21:00 to 08:00 (may cross midnight).
bool insideQuietHours(DateTime now, String start, String end) {
  int mins(String s, int fallbackHour) {
    final p = s.split(':');
    return (int.tryParse(p[0]) ?? fallbackHour) * 60 + (int.tryParse(p.length > 1 ? p[1] : '0') ?? 0);
  }

  final cur = now.hour * 60 + now.minute;
  final a = mins(start, 21), b = mins(end, 8);
  return a > b ? (cur >= a || cur < b) : (cur >= a && cur < b);
}

class PlannedNudge {
  final DateTime at;
  final NudgeMessage message;
  const PlannedNudge(this.at, this.message);

  Map<String, Object?> toJson() => {'at': at.millisecondsSinceEpoch, ...message.toJson()};
}

int _slots(String frequency) => switch (frequency) {
      'once' => 1,
      'twice' => 2,
      'thrice' => 3,
      _ => 0,
    };

DateTime? _at(DateTime day, String hhmm) {
  final p = hhmm.split(':');
  final h = int.tryParse(p[0]);
  final m = int.tryParse(p.length > 1 ? p[1] : '0');
  if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) return null;
  return DateTime(day.year, day.month, day.day, h, m);
}

/// Works out which nudges should go out over the next [days] days. The phone
/// is handed this list so reminders still arrive when the app is closed.
List<PlannedNudge> planNudges({
  required DateTime now,
  required String startFrequency,
  required List<String> startTimes,
  required String captureFrequency,
  required List<String> captureTimes,
  required String quietStart,
  required String quietEnd,
  required NudgeContext base,
  int days = 2,
  int maxPerDay = 3,
}) {
  final out = <PlannedNudge>[];
  for (var d = 0; d < days; d++) {
    final day = DateTime(now.year, now.month, now.day).add(Duration(days: d));
    final today = <PlannedNudge>[];
    void add(DateTime? at, NudgeMessage Function(NudgeContext) make, int slot) {
      if (at == null || !at.isAfter(now.add(const Duration(minutes: 1)))) return;
      if (insideQuietHours(at, quietStart, quietEnd)) return;
      if (today.any((n) => n.at.difference(at).inMinutes.abs() < 30)) return; // never two at once
      final ctx = NudgeContext(
        mainTitle: base.mainTitle,
        mainReason: base.mainReason,
        stepText: base.stepText,
        stepNumber: base.stepNumber,
        stepCount: base.stepCount,
        unsorted: base.unsorted,
        hearts: base.hearts,
        allowGames: base.allowGames,
        seed: nudgeSeed(at, slot),
      );
      today.add(PlannedNudge(at, make(ctx)));
    }

    var slot = 0;
    for (final t in startTimes.take(_slots(startFrequency))) {
      add(_at(day, t), composeStartHere, slot++);
    }
    for (final t in captureTimes.take(_slots(captureFrequency))) {
      add(_at(day, t), composeCapture, slot++);
    }
    today.sort((a, b) => a.at.compareTo(b.at));
    out.addAll(today.take(maxPerDay));
  }
  return out;
}
