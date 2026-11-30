// Algorithm Quest: program a little robot with blocks to reach the star.
// Pure logic so the levels can be tested without any screen.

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
