import 'dart:convert';

/// Helpers for a task's "small bites" (the sub_steps JSON list on a thought).

List<String> parseSubSteps(Object? raw) {
  if (raw is! String || raw.trim().isEmpty) return const [];
  try {
    final d = jsonDecode(raw);
    if (d is List) {
      return d.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
    }
  } catch (_) {}
  return const [];
}

String encodeSubSteps(Iterable<String> steps) =>
    jsonEncode(steps.map((s) => s.trim()).where((s) => s.isNotEmpty).toList());

/// Index of the step to work on next, clamped to the list. Equals steps.length
/// when every step is finished.
int currentStepIndex(Object? stored, int stepCount) {
  final i = (stored is num) ? stored.toInt() : 0;
  if (stepCount <= 0) return 0;
  return i.clamp(0, stepCount);
}

/// Moves the item at [index] to the back of [queue] ("not now"), keeping order
/// otherwise. Returns a new list.
List<T> deferToEnd<T>(List<T> queue, int index) {
  if (index < 0 || index >= queue.length) return List<T>.of(queue);
  final out = List<T>.of(queue);
  final item = out.removeAt(index);
  out.add(item);
  return out;
}

String formatClock(Duration d) {
  final s = d.inSeconds.clamp(0, 359999);
  final m = (s ~/ 60).toString().padLeft(2, '0');
  final r = (s % 60).toString().padLeft(2, '0');
  return '$m:$r';
}
