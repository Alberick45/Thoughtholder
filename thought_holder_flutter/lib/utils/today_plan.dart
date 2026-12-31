/// How many tasks Today puts in front of you at once. Everything else waits under "Also on Main".
const int todayFocusLimit = 5;

/// Three done is a good day. Past this, Today offers to move the rest.
const int todayEnough = 3;

/// The tasks to focus on now, and the ones that wait.
class TodayPlan<T> {
  final List<T> focus;
  final List<T> rest;
  const TodayPlan(this.focus, this.rest);
}

/// Splits [active] (already in the order you want, pinned first) into the first [limit]
/// and the rest. Order is kept and nothing is dropped. A limit below 1 counts as 1.
TodayPlan<T> planToday<T>(List<T> active, {int limit = todayFocusLimit}) {
  final n = limit < 1 ? 1 : limit;
  if (active.length <= n) return TodayPlan<T>(List<T>.of(active), const []);
  return TodayPlan<T>(active.sublist(0, n), active.sublist(n));
}
