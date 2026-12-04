// Algorithm Quest: program a little robot with blocks to reach the star.
// Pure logic so the levels can be tested without any screen.
import 'dart:math';

enum Cmd { forward, left, right }

abstract class Instr {
  const Instr();
  int get blocks;
}

class Move extends Instr {
  final Cmd cmd;
  const Move(this.cmd);
  @override
  int get blocks => 1;
}

/// "Repeat N times" around a few steps.
class Loop extends Instr {
  final int times;
  final List<Move> body;
  Loop(this.times, [List<Move>? body]) : body = body ?? <Move>[];
  @override
  int get blocks => 1 + body.length;
}

const forward = Move(Cmd.forward);
const turnLeft = Move(Cmd.left);
const turnRight = Move(Cmd.right);

int programBlocks(List<Instr> program) => program.fold(0, (n, i) => n + i.blocks);

/// Direction: 0 up, 1 right, 2 down, 3 left. y grows downward.
class Robot {
  final int x, y, dir;
  const Robot(this.x, this.y, this.dir);
}

class Level {
  final int number;
  final String name;
  final String lesson;
  final int w, h;
  final int startX, startY, startDir;
  final int goalX, goalY;
  final Set<int> walls; // y * w + x
  final int maxBlocks;
  final bool loops;
  final List<Instr> solution;
  const Level({
    required this.number,
    required this.name,
    required this.lesson,
    required this.w,
    required this.h,
    required this.startX,
    required this.startY,
    required this.startDir,
    required this.goalX,
    required this.goalY,
    this.walls = const {},
    required this.maxBlocks,
    this.loops = false,
    required this.solution,
  });

  bool isWall(int x, int y) => walls.contains(y * w + x);
}

class RunResult {
  final List<Robot> trail; // every position the robot stood in, first is the start
  final bool reached;
  final int bumps;
  const RunResult(this.trail, this.reached, this.bumps);
}

List<Cmd> flatten(List<Instr> program) {
  final out = <Cmd>[];
  for (final i in program) {
    if (i is Move) {
      out.add(i.cmd);
    } else if (i is Loop) {
      for (var n = 0; n < i.times; n++) {
        out.addAll(i.body.map((s) => s.cmd));
      }
    }
  }
  return out;
}

RunResult runProgram(Level level, List<Instr> program) {
  var r = Robot(level.startX, level.startY, level.startDir);
  final trail = <Robot>[r];
  var bumps = 0;
  var reached = r.x == level.goalX && r.y == level.goalY;
  for (final c in flatten(program)) {
    if (reached) break;
    switch (c) {
      case Cmd.left:
        r = Robot(r.x, r.y, (r.dir + 3) % 4);
      case Cmd.right:
        r = Robot(r.x, r.y, (r.dir + 1) % 4);
      case Cmd.forward:
        final nx = r.x + const [0, 1, 0, -1][r.dir];
        final ny = r.y + const [-1, 0, 1, 0][r.dir];
        final inside = nx >= 0 && ny >= 0 && nx < level.w && ny < level.h;
        if (!inside || level.isWall(nx, ny)) {
          bumps++;
        } else {
          r = Robot(nx, ny, r.dir);
        }
    }
    trail.add(r);
    if (r.x == level.goalX && r.y == level.goalY) reached = true;
  }
  return RunResult(trail, reached, bumps);
}

final algorithmLevels = <Level>[
  Level(
    number: 1,
    name: 'First steps',
    lesson: 'A program is a list of steps. The robot does them in order.',
    w: 5, h: 3, startX: 0, startY: 1, startDir: 1, goalX: 3, goalY: 1,
    maxBlocks: 5,
    solution: [forward, forward, forward],
  ),
  Level(
    number: 2,
    name: 'Turn the corner',
    lesson: 'Turning changes which way "forward" points.',
    w: 3, h: 3, startX: 0, startY: 2, startDir: 1, goalX: 2, goalY: 0,
    maxBlocks: 6,
    solution: [forward, forward, turnLeft, forward, forward],
  ),
  Level(
    number: 3,
    name: 'Around the wall',
    lesson: 'Walls stop the robot. Plan a path before you press Run.',
    w: 4, h: 4, startX: 0, startY: 3, startDir: 0, goalX: 2, goalY: 0,
    walls: {1 * 4 + 0},
    maxBlocks: 8,
    solution: [forward, turnRight, forward, forward, turnLeft, forward, forward],
  ),
  Level(
    number: 4,
    name: 'Say it once',
    lesson: 'A loop repeats steps for you. Writing the same thing six times is a sign to use one.',
    w: 6, h: 2, startX: 0, startY: 0, startDir: 1, goalX: 5, goalY: 0,
    maxBlocks: 3, loops: true,
    solution: [
      Loop(5, [forward])
    ],
  ),
  Level(
    number: 5,
    name: 'Staircase',
    lesson: 'A loop can hold several steps. Find the pattern that repeats.',
    w: 4, h: 4, startX: 0, startY: 3, startDir: 1, goalX: 3, goalY: 0,
    maxBlocks: 5, loops: true,
    solution: [
      Loop(3, [forward, turnLeft, forward, turnRight])
    ],
  ),
  Level(
    number: 6,
    name: 'Two loops',
    lesson: 'Programs can have more than one loop, with other steps between them.',
    w: 5, h: 5, startX: 0, startY: 0, startDir: 1, goalX: 4, goalY: 4,
    walls: {1 * 5 + 1, 2 * 5 + 2, 3 * 5 + 3},
    maxBlocks: 5, loops: true,
    solution: [
      Loop(4, [forward]),
      turnRight,
      Loop(4, [forward]),
    ],
  ),
  Level(
    number: 7,
    name: 'Zigzag',
    lesson: 'Look for the smallest group of steps that repeats, then loop that.',
    w: 5, h: 5, startX: 0, startY: 4, startDir: 0, goalX: 4, goalY: 0,
    maxBlocks: 5, loops: true,
    solution: [
      Loop(4, [forward, turnRight, forward, turnLeft])
    ],
  ),
  Level(
    number: 8,
    name: 'The detour',
    lesson: 'Break a big problem into smaller parts: go up, go across, come down.',
    w: 5, h: 5, startX: 0, startY: 2, startDir: 1, goalX: 4, goalY: 2,
    walls: {1 * 5 + 2, 2 * 5 + 2, 3 * 5 + 2},
    maxBlocks: 9, loops: true,
    solution: [
      turnLeft,
      Loop(2, [forward]),
      turnRight,
      Loop(4, [forward]),
      turnRight,
      Loop(2, [forward]),
    ],
  ),
];

// ------------------------------------------------------- endless later levels

/// How many levels exist in total: the hand-made ones, then made-up mazes.
const algorithmLevelCount = 40;

/// Level [index] (0-based). The first few teach; the rest are mazes made from
/// the level number, so every player sees the same one and each can be solved.
Level algorithmLevel(int index) =>
    index < algorithmLevels.length ? algorithmLevels[index] : _generatedLevel(index + 1);

final Map<int, Level> _generatedCache = {};

Level _generatedLevel(int number) => _generatedCache.putIfAbsent(number, () {
      final rng = Random(number * 7919 + 13);
      final grow = (number - algorithmLevels.length - 1) ~/ 4;
      final w = min(9, 5 + grow);
      final h = min(8, 5 + grow ~/ 2);
      for (var attempt = 0; attempt < 60; attempt++) {
        final walls = <int>{};
        final wallCount = ((w * h) * (0.10 + min(0.12, grow * 0.015))).round();
        while (walls.length < wallCount) {
          walls.add(rng.nextInt(w * h));
        }
        int free() {
          while (true) {
            final c = rng.nextInt(w * h);
            if (!walls.contains(c)) return c;
          }
        }
        final s = free(), g = free();
        if (s == g) continue;
        final startDir = rng.nextInt(4);
        final path = _shortestPath(w, h, walls, s % w, s ~/ w, startDir, g % w, g ~/ w);
        if (path == null || path.length < 6 + min(8, grow)) continue;
        final solution = _compress(path);
        final blocks = programBlocks(solution);
        return Level(
          number: number,
          name: 'Maze $number',
          lesson: grow < 3
              ? 'Plan the whole route first. Loops save blocks when a step repeats.'
              : 'Bigger maze, fewer spare blocks. Look for repeating patterns.',
          w: w,
          h: h,
          startX: s % w,
          startY: s ~/ w,
          startDir: startDir,
          goalX: g % w,
          goalY: g ~/ w,
          walls: walls,
          maxBlocks: blocks + 2,
          loops: true,
          solution: solution,
        );
      }
      // Fallback that is always solvable: an open straight corridor.
      return Level(
        number: number,
        name: 'Maze $number',
        lesson: 'A long straight run. One loop does it.',
        w: 9, h: 2, startX: 0, startY: 0, startDir: 1, goalX: 8, goalY: 0,
        maxBlocks: 3, loops: true,
        solution: [Loop(8, [forward])],
      );
    });

/// Shortest list of moves from the start to the goal (breadth first over
/// position and facing), or null if the goal cannot be reached.
List<Move>? _shortestPath(int w, int h, Set<int> walls, int sx, int sy, int sd, int gx, int gy) {
  int key(int x, int y, int d) => (y * w + x) * 4 + d;
  final prev = <int, int>{};
  final how = <int, Move>{};
  final queue = <int>[key(sx, sy, sd)];
  prev[queue.first] = -1;
  for (var qi = 0; qi < queue.length; qi++) {
    final k = queue[qi];
    final d = k % 4, cell = k ~/ 4, x = cell % w, y = cell ~/ w;
    if (x == gx && y == gy) {
      final out = <Move>[];
      var cur = k;
      while (prev[cur] != -1) {
        out.add(how[cur]!);
        cur = prev[cur]!;
      }
      return out.reversed.toList();
    }
    final next = <(int, Move)>[
      (key(x, y, (d + 3) % 4), turnLeft),
      (key(x, y, (d + 1) % 4), turnRight),
    ];
    final nx = x + const [0, 1, 0, -1][d], ny = y + const [-1, 0, 1, 0][d];
    if (nx >= 0 && ny >= 0 && nx < w && ny < h && !walls.contains(ny * w + nx)) {
      next.add((key(nx, ny, d), forward));
    }
    for (final (nk, m) in next) {
      if (prev.containsKey(nk)) continue;
      prev[nk] = k;
      how[nk] = m;
      queue.add(nk);
    }
  }
  return null;
}

/// Runs of three or more of the same step become a loop.
List<Instr> _compress(List<Move> path) {
  final out = <Instr>[];
  var i = 0;
  while (i < path.length) {
    var j = i;
    while (j < path.length && path[j].cmd == path[i].cmd) {
      j++;
    }
    final n = j - i;
    if (n >= 3) {
      out.add(Loop(n, [path[i]]));
    } else {
      out.addAll(path.sublist(i, j));
    }
    i = j;
  }
  return out;
}
