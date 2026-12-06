// Finds a working program for a level. Used to prove every level can be
// solved and to give each one a reference ("par") program to compare with.
import 'arena_engine.dart';

const _dx = [0, 1, 0, -1];
const _dy = [-1, 0, 1, 0];

class _Plan {
  final ArenaWorld w;
  final List<Act> out = [];
  _Plan(this.w);

  void _add(ActKind k) {
    out.add(Act(k));
    switch (k) {
      case ActKind.left:
        w.dir = (w.dir + 3) % 4;
      case ActKind.right:
        w.dir = (w.dir + 1) % 4;
      case ActKind.forward:
        final nx = w.frontX, ny = w.frontY;
        final c = w.cell(nx, ny);
        if (w.crates.contains(c)) {
          w.crates
            ..remove(c)
            ..add(w.cell(nx + _dx[w.dir], ny + _dy[w.dir]));
        }
        w.rx = nx;
        w.ry = ny;
      case ActKind.pick:
        w.held = w.items.remove(w.frontCell);
      case ActKind.drop:
        final f = w.frontCell!;
        if (w.bins.containsKey(f)) {
          w.held = null;
        } else {
          w.items[f] = w.held!;
          w.held = null;
        }
    }
  }

  /// Breadth first search over (cell, facing) to a state the test accepts.
  bool navigate(bool Function(int x, int y, int d) goal) {
    int key(int x, int y, int d) => (y * w.w + x) * 4 + d;
    final start = key(w.rx, w.ry, w.dir);
    final prev = <int, int>{start: -1};
    final how = <int, ActKind>{};
    final queue = <int>[start];
    for (var qi = 0; qi < queue.length; qi++) {
      final k = queue[qi];
      final d = k % 4, cell = k ~/ 4, x = cell % w.w, y = cell ~/ w.w;
      if (goal(x, y, d)) {
        final path = <ActKind>[];
        var cur = k;
        while (prev[cur] != -1) {
          path.add(how[cur]!);
          cur = prev[cur]!;
        }
        for (final a in path.reversed) {
          _add(a);
        }
        return true;
      }
      final next = <(int, ActKind)>[
        (key(x, y, (d + 3) % 4), ActKind.left),
        (key(x, y, (d + 1) % 4), ActKind.right),
      ];
      final nx = x + _dx[d], ny = y + _dy[d];
      if (w.isFree(nx, ny)) next.add((key(nx, ny, d), ActKind.forward));
      for (final (nk, a) in next) {
        if (prev.containsKey(nk)) continue;
        prev[nk] = k;
        how[nk] = a;
        queue.add(nk);
      }
    }
    return false;
  }

  bool faceCell(int target) =>
      navigate((x, y, d) => w.isFree(x, y) && w.inside(x + _dx[d], y + _dy[d]) && w.cell(x + _dx[d], y + _dy[d]) == target);

  bool pushCrates() {
    final assigned = <int>{};
    for (final c in w.crates.toList()..sort()) {
      final cx = c % w.w, cy = c ~/ w.w;
      int? bestDir, bestK, bestTarget;
      for (var d = 0; d < 4; d++) {
        final sx = cx - _dx[d], sy = cy - _dy[d];
        if (!w.isFree(sx, sy)) continue;
        for (var k = 1; k <= 12; k++) {
          final tx = cx + _dx[d] * k, ty = cy + _dy[d] * k;
          if (!w.inside(tx, ty) || !w.isFree(tx, ty)) break;
          final t = w.cell(tx, ty);
          if (w.targets.contains(t) && !assigned.contains(t)) {
            if (bestK == null || k < bestK) {
              bestK = k;
              bestDir = d;
              bestTarget = t;
            }
            break;
          }
        }
      }
      if (bestDir == null || bestK == null || bestTarget == null) {
        // Crates already standing on a target need no work.
        if (w.targets.contains(c)) {
          assigned.add(c);
          continue;
        }
        return false;
      }
      assigned.add(bestTarget);
      final d = bestDir;
      final sx = cx - _dx[d], sy = cy - _dy[d];
      if (!navigate((x, y, dd) => x == sx && y == sy && dd == d)) return false;
      for (var i = 0; i < bestK; i++) {
        _add(ActKind.forward);
      }
    }
    return true;
  }

  bool carryItems() {
    for (final entry in w.items.entries.toList()..sort((a, b) => a.key.compareTo(b.key))) {
      final at = entry.key, colour = entry.value;
      int? dest;
      for (final b in w.bins.entries) {
        if (b.value == colour) dest = b.key;
      }
      if (dest == null) {
        for (final s in (w.spots.toList()..sort())) {
          if (!w.items.containsKey(s)) {
            dest = s;
            break;
          }
        }
      }
      if (dest == null) continue; // a spare item nobody needs
      if (w.spots.contains(at)) continue; // already on a spot
      if (!faceCell(at)) return false;
      _add(ActKind.pick);
      if (!faceCell(dest)) return false;
      _add(ActKind.drop);
    }
    return true;
  }
}

/// A working action list for [level], or null if none was found.
List<Act>? planActions(ArenaLevel level) {
  final p = _Plan(level.newWorld());
  if (!p.pushCrates()) return null;
  if (!p.carryItems()) return null;
  final fin = p.w.finish;
  if (fin != null) {
    if (!p.navigate((x, y, d) => p.w.cell(x, y) == fin)) return null;
  }
  return p.out;
}

// -------------------------------------------------------- compression

bool _same(Node a, Node b) {
  if (a is Act && b is Act) return a.kind == b.kind && a.n == b.n;
  if (a is Repeat && b is Repeat) return a.times == b.times && _sameList(a.body, b.body);
  return false;
}

bool _sameList(List<Node> a, List<Node> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (!_same(a[i], b[i])) return false;
  }
  return true;
}

/// Joins runs of forward into one block, then folds repeating groups into loops.
List<Node> compressActions(List<Act> actions) {
  final list = <Node>[];
  for (final a in actions) {
    if (a.kind == ActKind.forward && list.isNotEmpty) {
      final last = list.last;
      if (last is Act && last.kind == ActKind.forward && last.n < ArenaLimits.maxForward) {
        last.n++;
        continue;
      }
    }
    list.add(Act(a.kind, a.kind == ActKind.forward ? 1 : 1));
  }
  while (true) {
    var bestSave = 0, bestI = -1, bestL = 0, bestReps = 0;
    for (var i = 0; i < list.length; i++) {
      for (var len = 1; len <= 40 && i + 2 * len <= list.length; len++) {
        var reps = 1;
        while (i + (reps + 1) * len <= list.length && reps < ArenaLimits.maxRepeat) {
          var ok = true;
          for (var j = 0; j < len; j++) {
            if (!_same(list[i + j], list[i + reps * len + j])) {
              ok = false;
              break;
            }
          }
          if (!ok) break;
          reps++;
        }
        if (reps < 2) continue;
        final body = countBlocks(list.sublist(i, i + len));
        final save = reps * body - (1 + body);
        if (save > bestSave) {
          bestSave = save;
          bestI = i;
          bestL = len;
          bestReps = reps;
        }
      }
    }
    if (bestSave <= 0) break;
    final body = list.sublist(bestI, bestI + bestL);
    list.replaceRange(bestI, bestI + bestL * bestReps, [Repeat(bestReps, body)]);
  }
  return list;
}

/// Plans, compresses and checks with the real simulator. Null if it fails.
List<Node>? planProgram(ArenaLevel level) {
  final acts = planActions(level);
  if (acts == null || acts.isEmpty) return null;
  final program = compressActions(acts);
  final r = runArena(level, program);
  return r.solved ? program : null;
}
