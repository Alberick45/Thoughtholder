/// What to put on the Board by itself: goal steps and put-off tasks, so they
/// stay in sight without crowding Today. Each is offered once, so a note you
/// remove stays removed, and only while there is [room].
List<String> boardAdditions({
  required Iterable<Map<String, dynamic>> goalSteps,
  required Iterable<Map<String, dynamic>> putOff,
  required Set<String> todayIds,
  required Set<String> pinnedIds,
  required Set<String> offered,
  required int room,
}) {
  final out = <String>[];
  for (final t in [...putOff, ...goalSteps]) {
    if (out.length >= room) break;
    final id = '${t['id']}';
    if (offered.contains(id) || pinnedIds.contains(id) || todayIds.contains(id) || out.contains(id)) continue;
    out.add(id);
  }
  return out;
}
