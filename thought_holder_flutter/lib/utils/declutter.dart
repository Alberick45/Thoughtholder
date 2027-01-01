/// The daily tidy-up that starts when too many ideas are waiting to be sorted.
const declutterLimit = 30;
const declutterDaily = 10;

/// Ids sorted today, after the unsorted pile went from [before] to [now].
/// Leaving the pile counts (filed, finished or trashed); coming back (Undo) takes
/// it off again. Ids not in [existing] vanished altogether and do not count.
Set<String> sortedAfter(Set<String> today, Set<String> before, Set<String> now, Set<String> existing) => {
      ...today,
      ...before.difference(now).where(existing.contains),
    }.difference(now);

String declutterCheer(int sorted, int left) {
  if (left <= declutterLimit) return 'You did it! Your pile is under control.';
  if (sorted > declutterDaily) return 'Amazing: ${sorted - declutterDaily} past your goal. Keep going if you like.';
  if (sorted == declutterDaily) return 'Goal reached! Well done.';
  final more = declutterDaily - sorted;
  if (sorted == 0) return 'Sort $declutterDaily today. Start with just one.';
  if (more == 1) return '1 more to go. You are nearly there!';
  if (sorted >= declutterDaily ~/ 2) return '$more more to go. Over halfway, keep it up!';
  return '$more more to go. You are doing great.';
}
