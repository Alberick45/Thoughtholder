// Robot Missions engine: a small, deterministic, turn-based simulator.
// Pure Dart (no Flutter) so every rule can be tested and reused.
//
// A program is a tree of nodes. The simulator runs it on a grid and returns
// every step so a screen can play it back. Same program, same result, always.

// ----------------------------------------------------------------- limits

class ArenaLimits {
  ArenaLimits._();
  static const int maxBlocks = 150;
  static const int maxDepth = 6;
  static const int maxLoopIterations = 9000;
  static const int maxActions = 1800;
  static const int maxForward = 9;
  static const int maxRepeat = 30;
  static const int maxSourceChars = 8000;
}

// -------------------------------------------------------------- vehicle

enum Part {
  gripper('Gripper', 0.5, 'Pick up and put down items'),
  plow('Plow', 0.8, 'Push crates'),
  sensor('Sensor', 1.0, 'Lets the program check things (if, repeat until)'),
  turbo('Turbo wheels', 2.0, 'Drive a cell in 0.7 s instead of 1.0 s');

  final String label;
  final double cost;
  final String does;
  const Part(this.label, this.cost, this.does);
}

typedef Vehicle = Set<Part>;

double partsCost(Vehicle v) => v.fold(0.0, (a, p) => a + p.cost);

// ------------------------------------------------------------- program

enum ActKind { forward, left, right, pick, drop }

enum Cond {
  pathClear('path ahead is clear'),
  itemAhead('an item is in front'),
  binAhead('a bin is in front'),
  holding('I am holding an item'),
  onFinish('I am on the finish pad'),
  binMatches('the bin ahead matches my item'),
  crateAhead('a crate is in front'),
  spotEmpty('an empty build spot is in front');

  final String label;
  const Cond(this.label);
}

/// One statement. Mutable on purpose so the block editor can edit in place;
/// the simulator never changes a node.
abstract class Node {
  int get blocks;
}

class Act extends Node {
  ActKind kind;
  int n; // only used by forward
  Act(this.kind, [this.n = 1]);
  @override
  int get blocks => 1;
}

class Repeat extends Node {
  int times;
  final List<Node> body;
  Repeat(this.times, [List<Node>? body]) : body = body ?? <Node>[];
  @override
  int get blocks => 1 + countBlocks(body);
}

/// Repeat until the condition is true (or, when [negate], until it is false).
class Until extends Node {
  Cond cond;
  bool negate;
  final List<Node> body;
  Until(this.cond, {this.negate = false, List<Node>? body}) : body = body ?? <Node>[];
  @override
  int get blocks => 1 + countBlocks(body);
}

class If extends Node {
  Cond cond;
  bool negate;
  final List<Node> then;
  final List<Node> orElse;
  If(this.cond, {this.negate = false, List<Node>? then, List<Node>? orElse})
      : then = then ?? <Node>[],
        orElse = orElse ?? <Node>[];
  @override
  int get blocks => 1 + countBlocks(then) + countBlocks(orElse);
}

int countBlocks(List<Node> program) => program.fold(0, (n, i) => n + i.blocks);

int programDepth(List<Node> program) {
  var d = 0;
  for (final n in program) {
    final inner = switch (n) {
      Repeat r => programDepth(r.body),
      Until u => programDepth(u.body),
      If i => programDepth(i.then) > programDepth(i.orElse) ? programDepth(i.then) : programDepth(i.orElse),
      _ => 0,
    };
    if (n is! Act && inner + 1 > d) d = inner + 1;
  }
  return d;
}

bool usesConditions(List<Node> program) {
  for (final n in program) {
    if (n is Until || n is If) return true;
    if (n is Repeat && usesConditions(n.body)) return true;
  }
  return false;
}

bool usesGripper(List<Node> program) {
  for (final n in program) {
    if (n is Act && (n.kind == ActKind.pick || n.kind == ActKind.drop)) return true;
    final inner = switch (n) {
      Repeat r => usesGripper(r.body),
      Until u => usesGripper(u.body),
      If i => usesGripper(i.then) || usesGripper(i.orElse),
      _ => false,
    };
    if (inner) return true;
  }
  return false;
}

// ------------------------------------------------------------- the map

/// Map symbols:  # wall   . floor   * finish pad   > < ^ v robot start
/// r b y g item   R B Y G bin (same colour only)   c crate   x crate target
/// o build spot (an item must be put down on it)
class ArenaLevel {
  final String id;
  final String name;
  final String lesson;
  final String group; // Training, Village, ...
  final int number; // 1-based inside its group
  final List<String> rows;

  /// Set after the level was proved solvable; the reference ("par") program.
  List<Node>? par;
  double? parScore;

  ArenaLevel({
    required this.id,
    required this.name,
    required this.lesson,
    required this.group,
    required this.number,
    required this.rows,
  });

  int get h => rows.length;
  int get w => rows.first.length;

  ArenaWorld newWorld() => ArenaWorld.fromRows(rows);

  /// Parts the level cannot be played without.
  Vehicle get required {
    final world = newWorld();
    return {
      if (world.items.isNotEmpty || world.bins.isNotEmpty) Part.gripper,
      if (world.crates.isNotEmpty) Part.plow,
    };
  }
}

// ----------------------------------------------------------- the world

const _dx = [0, 1, 0, -1];
const _dy = [-1, 0, 1, 0];

class ArenaWorld {
  final int w, h;
  final Set<int> walls;
  final Set<int> targets;
  final Set<int> spots;
  final Map<int, String> bins; // cell -> lowercase colour
  final int? finish;
  final Map<int, String> items; // cell -> colour
  final Set<int> crates;
  final Map<String, int> delivered; // colour -> count
  final Set<String> binColours;
  int rx, ry, dir;
  String? held;

  ArenaWorld._({
    required this.w,
    required this.h,
    required this.walls,
    required this.targets,
    required this.spots,
    required this.bins,
    required this.finish,
    required this.items,
    required this.crates,
    required this.delivered,
    required this.binColours,
    required this.rx,
    required this.ry,
    required this.dir,
    required this.held,
  });

  factory ArenaWorld.fromRows(List<String> rows) {
    final h = rows.length, w = rows.first.length;
    final walls = <int>{}, targets = <int>{}, spots = <int>{}, crates = <int>{};
    final bins = <int, String>{}, items = <int, String>{};
    int? finish;
    var rx = 0, ry = 0, dir = 1;
    for (var y = 0; y < h; y++) {
      assert(rows[y].length == w, 'map rows must have the same length');
      for (var x = 0; x < w; x++) {
        final c = rows[y][x];
        final i = y * w + x;
        switch (c) {
          case '#':
            walls.add(i);
          case '*':
            finish = i;
          case '^':
          case '>':
          case 'v':
          case '<':
            rx = x;
            ry = y;
            dir = '^>v<'.indexOf(c);
          case 'r':
          case 'b':
          case 'y':
          case 'g':
            items[i] = c;
          case 'R':
          case 'B':
          case 'Y':
          case 'G':
            bins[i] = c.toLowerCase();
          case 'c':
            crates.add(i);
          case 'x':
            targets.add(i);
          case 'o':
            spots.add(i);
        }
      }
    }
    return ArenaWorld._(
      w: w,
      h: h,
      walls: walls,
      targets: targets,
      spots: spots,
      bins: bins,
      finish: finish,
      items: items,
      crates: crates,
      delivered: {},
      binColours: bins.values.toSet(),
      rx: rx,
      ry: ry,
      dir: dir,
      held: null,
    );
  }

  ArenaWorld clone() => ArenaWorld._(
        w: w,
        h: h,
        walls: walls,
        targets: targets,
        spots: spots,
        bins: bins,
        finish: finish,
        items: Map.of(items),
        crates: Set.of(crates),
        delivered: Map.of(delivered),
        binColours: binColours,
        rx: rx,
        ry: ry,
        dir: dir,
        held: held,
      );

  int cell(int x, int y) => y * w + x;
  bool inside(int x, int y) => x >= 0 && y >= 0 && x < w && y < h;

  /// A cell the robot could drive into (nothing solid on it).
  bool isFree(int x, int y) {
    if (!inside(x, y)) return false;
    final c = cell(x, y);
    return !walls.contains(c) && !bins.containsKey(c) && !items.containsKey(c) && !crates.contains(c);
  }

  int get frontX => rx + _dx[dir];
  int get frontY => ry + _dy[dir];
  int? get frontCell => inside(frontX, frontY) ? cell(frontX, frontY) : null;

  bool check(Cond c) {
    final f = frontCell;
    switch (c) {
      case Cond.pathClear:
        return isFree(frontX, frontY);
      case Cond.itemAhead:
        return f != null && items.containsKey(f);
      case Cond.binAhead:
        return f != null && bins.containsKey(f);
      case Cond.holding:
        return held != null;
      case Cond.onFinish:
        return finish != null && cell(rx, ry) == finish;
      case Cond.binMatches:
        return f != null && held != null && bins[f] == held;
      case Cond.crateAhead:
        return f != null && crates.contains(f);
      case Cond.spotEmpty:
        return f != null && spots.contains(f) && !items.containsKey(f);
    }
  }

  /// The jobs left: empty means the level is solved.
  List<String> get unfinished {
    final out = <String>[];
    for (final t in targets) {
      if (!crates.contains(t)) out.add('a crate still needs to reach its X');
    }
    for (final s in spots) {
      if (!items.containsKey(s)) out.add('a build spot still needs an item');
    }
    for (final e in items.entries) {
      if (binColours.contains(e.value) && !spots.contains(e.key)) {
        out.add('a ${colourName(e.value)} item is not in its bin');
      }
    }
    if (held != null && binColours.contains(held)) out.add('the robot is still holding a ${colourName(held!)} item');
    if (finish != null && cell(rx, ry) != finish) out.add('the robot is not on the finish pad');
    return out;
  }

  bool get solved => unfinished.isEmpty;
}

String colourName(String c) => switch (c) {
      'r' => 'red',
      'b' => 'blue',
      'y' => 'yellow',
      'g' => 'green',
      _ => c,
    };

// ---------------------------------------------------------- simulation

class StepFrame {
  final int x, y, dir;
  final String? held;
  final Map<int, String> items;
  final Set<int> crates;
  final double time;
  final String label;
  final bool bumped;
  const StepFrame(this.x, this.y, this.dir, this.held, this.items, this.crates, this.time, this.label, this.bumped);
}

class ArenaError implements Exception {
  final String message;
  ArenaError(this.message);
  @override
  String toString() => message;
}

class RunOutcome {
  final bool solved;
  final double time;
  final int blocks;
  final double parts;
  final List<StepFrame> frames;
  final List<String> missing;
  final String? error;
  const RunOutcome({
    required this.solved,
    required this.time,
    required this.blocks,
    required this.parts,
    required this.frames,
    required this.missing,
    this.error,
  });

  /// Lower is better.
  double get score => time + 0.6 * blocks + parts;

  /// One number for ranking: score, then fewer blocks, then cheaper parts.
  int get rankKey => (score * 1000000).round() + blocks * 1000 + (parts * 10).round();
}

/// Checks a program against the rules before it runs. Returns a message, or null.
String? validateProgram(List<Node> program, Vehicle vehicle) {
  if (program.isEmpty) return 'The program is empty. Add a block first.';
  final blocks = countBlocks(program);
  if (blocks > ArenaLimits.maxBlocks) return 'Too many blocks ($blocks). The limit is ${ArenaLimits.maxBlocks}.';
  if (programDepth(program) > ArenaLimits.maxDepth) return 'Blocks are nested too deeply (limit ${ArenaLimits.maxDepth}).';
  if (usesGripper(program) && !vehicle.contains(Part.gripper)) return 'Picking up and putting down need the Gripper. Fit it in the Garage.';
  if (usesConditions(program) && !vehicle.contains(Part.sensor)) return 'if and repeat until need the Sensor. Fit it in the Garage.';
  String? walk(List<Node> list) {
    for (final n in list) {
      if (n is Act && n.kind == ActKind.forward && (n.n < 1 || n.n > ArenaLimits.maxForward)) {
        return 'Forward can drive 1 to ${ArenaLimits.maxForward} cells.';
      }
      if (n is Repeat && (n.times < 1 || n.times > ArenaLimits.maxRepeat)) {
        return 'Repeat can run 1 to ${ArenaLimits.maxRepeat} times.';
      }
      final inner = switch (n) {
        Repeat r => walk(r.body),
        Until u => walk(u.body),
        If i => walk(i.then) ?? walk(i.orElse),
        _ => null,
      };
      if (inner != null) return inner;
    }
    return null;
  }

  return walk(program);
}

class _Runner {
  final ArenaWorld w;
  final Vehicle vehicle;
  final List<StepFrame> frames = [];
  double time = 0;
  int actions = 0;
  int iterations = 0;
  _Runner(this.w, this.vehicle);

  void snap(String label, {bool bumped = false}) {
    frames.add(StepFrame(w.rx, w.ry, w.dir, w.held, Map.of(w.items), Set.of(w.crates), time, label, bumped));
  }

  void _count() {
    actions++;
    if (actions > ArenaLimits.maxActions) {
      throw ArenaError('The run took more than ${ArenaLimits.maxActions} actions, so it was stopped.');
    }
  }

  void act(Act a) {
    switch (a.kind) {
      case ActKind.left:
        _count();
        w.dir = (w.dir + 3) % 4;
        time += 0.5;
        snap('turn left');
      case ActKind.right:
        _count();
        w.dir = (w.dir + 1) % 4;
        time += 0.5;
        snap('turn right');
      case ActKind.forward:
        _forward(a.n);
      case ActKind.pick:
        _count();
        final f = w.frontCell;
        if (!vehicle.contains(Part.gripper) || w.held != null || f == null || !w.items.containsKey(f)) {
          time += 0.5;
          snap('nothing to pick up', bumped: true);
        } else {
          w.held = w.items.remove(f);
          time += 1.0;
          snap('pick up');
        }
      case ActKind.drop:
        _count();
        _drop();
    }
  }

  void _forward(int n) {
    for (var i = 0; i < n; i++) {
      _count();
      final nx = w.frontX, ny = w.frontY;
      if (!w.inside(nx, ny)) {
        time += 0.5;
        snap('blocked', bumped: true);
        return;
      }
      final c = w.cell(nx, ny);
      if (w.crates.contains(c)) {
        // Push: needs the plow and a free cell beyond.
        final bx = nx + _dx[w.dir], by = ny + _dy[w.dir];
        if (!vehicle.contains(Part.plow) || !w.isFree(bx, by)) {
          time += 0.5;
          snap('cannot push', bumped: true);
          return;
        }
        w.crates
          ..remove(c)
          ..add(w.cell(bx, by));
        w.rx = nx;
        w.ry = ny;
        time += (vehicle.contains(Part.turbo) ? 0.7 : 1.0) + 0.3;
        snap('push');
        continue;
      }
      if (!w.isFree(nx, ny)) {
        time += 0.5;
        snap('blocked', bumped: true);
        return;
      }
      w.rx = nx;
      w.ry = ny;
      time += vehicle.contains(Part.turbo) ? 0.7 : 1.0;
      snap('forward');
    }
  }

  void _drop() {
    final f = w.frontCell;
    if (!vehicle.contains(Part.gripper) || w.held == null || f == null) {
      time += 0.5;
      snap('nothing to put down', bumped: true);
      return;
    }
    if (w.bins.containsKey(f)) {
      if (w.bins[f] == w.held) {
        w.delivered[w.held!] = (w.delivered[w.held!] ?? 0) + 1;
        w.held = null;
        time += 1.0;
        snap('delivered');
      } else {
        time += 0.5;
        snap('wrong bin', bumped: true);
      }
      return;
    }
    if (w.walls.contains(f) || w.items.containsKey(f) || w.crates.contains(f)) {
      time += 0.5;
      snap('no room', bumped: true);
      return;
    }
    w.items[f] = w.held!;
    w.held = null;
    time += 1.0;
    snap('put down');
  }

  bool _test(Cond c, bool negate) {
    time += 0.1;
    final v = w.check(c);
    return negate ? !v : v;
  }

  void run(List<Node> list) {
    for (final n in list) {
      switch (n) {
        case Act a:
          act(a);
        case Repeat r:
          for (var i = 0; i < r.times; i++) {
            _loopTick();
            run(r.body);
          }
        case Until u:
          while (!_test(u.cond, u.negate)) {
            _loopTick();
            run(u.body);
          }
        case If i:
          run(_test(i.cond, i.negate) ? i.then : i.orElse);
        default:
          break;
      }
    }
  }

  void _loopTick() {
    iterations++;
    if (iterations > ArenaLimits.maxLoopIterations) {
      throw ArenaError('A loop ran too long (more than ${ArenaLimits.maxLoopIterations} turns), so it was stopped.');
    }
  }
}

/// Runs [program] on [level] with the level's required parts plus [chosen].
RunOutcome runArena(ArenaLevel level, List<Node> program, {Vehicle chosen = const {}}) {
  final vehicle = {...level.required, ...chosen};
  final blocks = countBlocks(program);
  final parts = partsCost(vehicle);
  final bad = validateProgram(program, vehicle);
  if (bad != null) {
    return RunOutcome(solved: false, time: 0, blocks: blocks, parts: parts, frames: const [], missing: const [], error: bad);
  }
  final world = level.newWorld();
  final r = _Runner(world, vehicle)..snap('start');
  String? error;
  try {
    r.run(program);
  } on ArenaError catch (e) {
    error = e.message;
  }
  final missing = world.unfinished;
  return RunOutcome(
    solved: error == null && missing.isEmpty,
    time: r.time,
    blocks: blocks,
    parts: parts,
    frames: r.frames,
    missing: missing,
    error: error,
  );
}
