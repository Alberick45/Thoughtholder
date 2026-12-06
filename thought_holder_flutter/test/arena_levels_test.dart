import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/games/arena/arena_campaign.dart';
import 'package:thought_holder_flutter/games/arena/arena_engine.dart';

void main() {
  test('all 111 levels exist, are solvable, and have a reference program', () {
    final ids = arenaLevelIds;
    expect(ids.length, arenaLevelCount);
    final fallbacks = <String>[];
    for (final id in ids) {
      final l = arenaLevel(id);
      expect(l.par, isNotNull, reason: '$id (${l.name}) has no solvable par');
      final r = runArena(l, l.par!);
      expect(r.solved, isTrue, reason: '$id par does not solve it: ${r.missing} ${r.error}');
      if (id.startsWith('c') && l.rows.length == 3 && l.rows.first.length == 7) fallbacks.add(id);
    }
    // ignore: avoid_print
    print('fallback levels: $fallbacks');
    expect(fallbacks.length, lessThan(5));
  });
}
