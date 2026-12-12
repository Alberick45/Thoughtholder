/// How often a task comes back after it is ticked. Pure, so it can be tested.
enum Repeat { none, daily, weekly }

/// Reads the stored `recurrence` text. A task repeats only when the person chose it:
/// nothing stored, "none" or anything unknown means it does not repeat.
/// (It used to be daily for every Main and Sides task, which brought finished tasks back unasked.)
Repeat repeatOf(String? recurrence) {
  switch (recurrence?.trim().toLowerCase()) {
    case 'daily':
      return Repeat.daily;
    case 'weekly':
      return Repeat.weekly;
    default:
      return Repeat.none;
  }
}

/// The text stored for [r]. "none" is written out so a later change of rules never guesses.
String repeatToStored(Repeat r) => r.name;

/// Should a ticked task be reset to undone now?
/// [lastDoneMs] is when it was last completed; [now] is the current time.
bool shouldResetRepeat(Repeat r, int lastDoneMs, DateTime now) {
  switch (r) {
    case Repeat.none:
      return false;
    case Repeat.daily:
      return lastDoneMs < DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
    case Repeat.weekly:
      final monday = now.subtract(Duration(days: now.weekday - 1));
      return lastDoneMs < DateTime(monday.year, monday.month, monday.day).millisecondsSinceEpoch;
  }
}

/// Short label for a chip next to the task, or null when it does not repeat.
String? repeatLabel(Repeat r) {
  switch (r) {
    case Repeat.none:
      return null;
    case Repeat.daily:
      return 'Daily';
    case Repeat.weekly:
      return 'Weekly';
  }
}
