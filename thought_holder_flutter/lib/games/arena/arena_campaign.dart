// The levels of Robot Missions: 11 hand-made Training levels and a campaign of
// 100 made-up levels in four districts. Every level is built from its number,
// so every player sees the same one, and every level is proved solvable by the
// planner before it is used.
import 'arena_engine.dart';
import 'arena_planner.dart';

class ArenaGroup {
  final String id; // training, village, yard, town, mega
  final String name;
  final String blurb;
  final int count;
  final int firstIndex; // index in the all-levels order
  const ArenaGroup(this.id, this.name, this.blurb, this.count, this.firstIndex);
}

const arenaGroups = <ArenaGroup>[
  ArenaGroup('training', 'Training', 'Learn driving, turns, pick and place, loops and sensors', 11, 0),
  ArenaGroup('village', 'Village', 'Water for the school, sorting rubbish, parking', 25, 11),
  ArenaGroup('yard', 'Building Yard', 'Push crates onto targets, build a brick wall', 25, 36),
  ArenaGroup('town', 'Town', 'A mix of water, sorting, crates and walls', 25, 61),
  ArenaGroup('mega', 'Megacity', 'Up to 8 jobs on big maps', 25, 86),
];

const int arenaLevelCount = 111;

/// Level ids in play order: l1..l11 then c1..c100.
List<String> get arenaLevelIds => [
      for (var i = 1; i <= 11; i++) 'l$i',
      for (var i = 1; i <= 100; i++) 'c$i',
    ];

ArenaGroup groupOfIndex(int index) => arenaGroups.lastWhere((g) => index >= g.firstIndex);

final Map<String, ArenaLevel> _cache = {};

/// The level for [id] (`l1`..`l11`, `c1`..`c100`), with its reference program.
ArenaLevel arenaLevel(String id) => _cache.putIfAbsent(id, () => _build(id));

ArenaLevel arenaLevelAt(int index) => arenaLevel(arenaLevelIds[index]);

ArenaLevel _build(String id) {
  final isTraining = id.startsWith('l');
  final n = int.parse(id.substring(1));
  final level = isTraining ? _training[n - 1] : _campaign(n);
  final par = planProgram(level);
  if (par != null) {
    level.par = par;
    level.parScore = runArena(level, par).score;
  }
  return level;
}

// ------------------------------------------------------------ training

ArenaLevel _t(int n, String name, String lesson, List<String> rows) =>
    ArenaLevel(id: 'l$n', name: name, lesson: lesson, group: 'Training', number: n, rows: rows);

final List<ArenaLevel> _training = [
  _t(1, 'Roll Out', 'Drive forward to the finish pad. Forward can go up to 9 cells in one block.', [
    '.......',
    '>.....*',
    '.......',
  ]),
  _t(2, 'Corner Cut', 'Turning changes which way forward points. Plan the route first.', [
    '....*',
    '.###.',
    '>....',
  ]),
  _t(3, 'Pick & Place', 'Pick up the item in front, carry it, and put it down in the bin of the same colour.', [
    '.....',
    '>r.R.',
    '.....',
  ]),
  _t(4, 'Switchback', 'A winding road. Fewer blocks means a better score, so look for repeats.', [
    '>....',
    '####.',
    '.....',
    '.####',
    '*....',
  ]),
  _t(5, 'Staircase', 'The same few steps again and again. A repeat block counts as one block plus what is inside.', [
    '####*',
    '###..',
    '##..#',
    '#..##',
    '>.###',
  ]),
  _t(6, 'Castle Wall', 'Carry bricks to the marked spots and put them down to build the wall.', [
    '......',
    '.ooo..',
    '......',
    '>y.y.y',
  ]),
  _t(7, 'Left Hook', 'Left and right turns in a long road. Turning costs time, so cut the extra ones.', [
    '*....',
    '####.',
    '.....',
    '.####',
    '....<',
  ]),
  _t(8, 'Double Delivery', 'Two items, one bin. A loop around pick, drive, put down, drive back can do both.', [
    '.......',
    '>r.rR..',
    '.......',
  ]),
  _t(9, 'Sort Run', 'Each colour goes only into its own bin. A wrong bin wastes time.', [
    '.......',
    '.r...b.',
    '>......',
    '..R.B..',
    '.......',
  ]),
  _t(10, 'Sensor Run', 'Fit the Sensor. "Repeat until I am on the finish pad" with "if the path is clear" finds the way for you.', [
    '>....#',
    '####.#',
    '*....#',
  ]),
  _t(11, 'Maze Runner', 'A long maze. Use sensors and repeats, or plan every turn. Either can win.', [
    '>...#.....',
    '###.#.###.',
    '....#.#...',
    '.####.#.##',
    '......#..*',
  ]),
];

// ------------------------------------------------------------ campaign

enum _Job { water, food, plastic, glass, crate, wall, park }

const _binColour = {_Job.water: 'b', _Job.food: 'g', _Job.plastic: 'y', _Job.glass: 'r'};

String _jobText(_Job j) => switch (j) {
      _Job.water => 'carry water to the school tank',
      _Job.food => 'put food waste in the green bin',
      _Job.plastic => 'put plastic in the yellow bin',
      _Job.glass => 'put glass in the red bin',
      _Job.crate => 'push a crate onto its X',
      _Job.wall => 'put a brick on the wall spot',
      _Job.park => 'finish on the pad',
    };

class _Rng {
  int _s;
  _Rng(int seed) : _s = (seed * 2654435761 + 12345) & 0xFFFFFFFF {
    if (_s == 0) _s = 0x9E3779B9;
  }
  int next(int n) {
    _s ^= (_s << 13) & 0xFFFFFFFF;
    _s ^= _s >> 17;
    _s ^= (_s << 5) & 0xFFFFFFFF;
    return _s % n;
  }
}

const _districtNames = ['Village', 'Building Yard', 'Town', 'Megacity'];

ArenaLevel _campaign(int n) {
  final d = (n - 1) ~/ 25;
  final inDistrict = (n - 1) % 25;
  final stage = inDistrict ~/ 5;
  final idx = inDistrict % 5;
  for (var attempt = 0; attempt < 80; attempt++) {
    final level = _tryGenerate(n, d, stage, idx, attempt);
    if (level != null && planProgram(level) != null) return level;
  }
  return _fallback(n, d, inDistrict + 1);
}

ArenaLevel _fallback(int n, int d, int number) => ArenaLevel(
      id: 'c$n',
      name: '${_districtNames[d]} $number',
      lesson: 'A short delivery to start.',
      group: _districtNames[d],
      number: number,
      rows: const [
        '.......',
        '>b.B...',
        '.......',
      ],
    );

ArenaLevel? _tryGenerate(int n, int d, int stage, int idx, int attempt) {
  final rng = _Rng(n * 7919 + attempt * 104729 + 17);
  const widths = [
    [7, 8, 8, 9, 9],
    [8, 9, 9, 10, 10],
    [10, 11, 11, 12, 12],
    [16, 16, 16, 16, 16],
  ];
  const heights = [
    [6, 6, 7, 7, 7],
    [7, 7, 8, 8, 8],
    [8, 9, 9, 10, 10],
    [12, 12, 12, 12, 12],
  ];
  final w = widths[d][stage], h = heights[d][stage];
  final count = switch (d) { 0 => stage + 1, 1 => stage + 1, 2 => stage + 2, _ => stage + 4 };
  final pool = switch (d) {
    0 => [_Job.water, _Job.food, _Job.plastic, _Job.glass],
    1 => [_Job.crate, _Job.wall],
    2 => [_Job.water, _Job.food, _Job.plastic, _Job.crate, _Job.wall],
    _ => [_Job.water, _Job.food, _Job.plastic, _Job.glass, _Job.crate, _Job.wall],
  };
  final jobs = <_Job>[];
  final wantPark = idx.isOdd;
  for (var i = 0; i < count; i++) {
    if (wantPark && i == count - 1) {
      jobs.add(_Job.park);
    } else if (i == 0 && idx == 0) {
      jobs.add(pool[stage % pool.length]);
    } else {
      jobs.add(pool[rng.next(pool.length)]);
    }
  }

  // Bricks need a colour that has no bin, or they would have to go in a bin.
  final binColours = {for (final j in jobs) if (_binColour[j] != null) _binColour[j]!};
  String? brick;
  for (final c in const ['y', 'r', 'g', 'b']) {
    if (!binColours.contains(c)) {
      brick = c;
      break;
    }
  }
  for (var i = 0; i < jobs.length; i++) {
    if (jobs[i] == _Job.wall && brick == null) jobs[i] = _Job.crate;
  }

  final grid = [for (var y = 0; y < h; y++) List.filled(w, '.')];
  final reserved = <int>{};
  int at(int x, int y) => y * w + x;
  bool open(int x, int y) => x >= 0 && y >= 0 && x < w && y < h && grid[y][x] == '.' && !reserved.contains(at(x, y));
  int openNeighbours(int x, int y) {
    var c = 0;
    for (var k = 0; k < 4; k++) {
      final nx = x + const [0, 1, 0, -1][k], ny = y + const [-1, 0, 1, 0][k];
      if (nx >= 0 && ny >= 0 && nx < w && ny < h && grid[ny][nx] == '.') c++;
    }
    return c;
  }

  (int, int)? pick({int minOpen = 2}) {
    for (var t = 0; t < 300; t++) {
      final x = rng.next(w), y = rng.next(h);
      if (open(x, y) && openNeighbours(x, y) >= minOpen) return (x, y);
    }
    return null;
  }

  // Start.
  final s = pick(minOpen: 3);
  if (s == null) return null;
  grid[s.$2][s.$1] = '>^v<'[rng.next(4)];
  reserved.add(at(s.$1, s.$2));

  // Walls first, away from the start, a few more on later stages.
  final wallCount = (w * h * (0.05 + 0.012 * stage + (d >= 2 ? 0.03 : 0))).round();
  for (var i = 0; i < wallCount; i++) {
    final p = pick(minOpen: 3);
    if (p == null) break;
    if ((p.$1 - s.$1).abs() + (p.$2 - s.$2).abs() < 2) continue;
    grid[p.$2][p.$1] = '#';
  }

  final placedBins = <String>{};
  final spotCells = <(int, int)>[];
  for (final job in jobs) {
    switch (job) {
      case _Job.water:
      case _Job.food:
      case _Job.plastic:
      case _Job.glass:
        final col = _binColour[job]!;
        if (!placedBins.contains(col)) {
          final b = pick();
          if (b == null) return null;
          grid[b.$2][b.$1] = col.toUpperCase();
          placedBins.add(col);
        }
        final it = pick();
        if (it == null) return null;
        grid[it.$2][it.$1] = col;
      case _Job.crate:
        var done = false;
        for (var t = 0; t < 200 && !done; t++) {
          final c = pick();
          if (c == null) return null;
          final dir = rng.next(4);
          final k = 1 + rng.next(4);
          final dx = const [0, 1, 0, -1][dir], dy = const [-1, 0, 1, 0][dir];
          final sx = c.$1 - dx, sy = c.$2 - dy;
          if (!open(sx, sy)) continue;
          var clear = true;
          for (var i = 1; i <= k; i++) {
            if (!open(c.$1 + dx * i, c.$2 + dy * i)) clear = false;
          }
          if (!clear) continue;
          grid[c.$2][c.$1] = 'c';
          grid[c.$2 + dy * k][c.$1 + dx * k] = 'x';
          for (var i = -1; i <= k; i++) {
            reserved.add(at(c.$1 + dx * i, c.$2 + dy * i));
          }
          done = true;
        }
        if (!done) return null;
      case _Job.wall:
        (int, int)? spot;
        // Try to extend the wall next to the last spot.
        if (spotCells.isNotEmpty) {
          final (lx, ly) = spotCells.last;
          for (final (ox, oy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
            if (open(lx + ox, ly + oy) && openNeighbours(lx + ox, ly + oy) >= 2) {
              spot = (lx + ox, ly + oy);
              break;
            }
          }
        }
        spot ??= pick();
        if (spot == null) return null;
        grid[spot.$2][spot.$1] = 'o';
        spotCells.add(spot);
        final it = pick();
        if (it == null) return null;
        grid[it.$2][it.$1] = brick!;
      case _Job.park:
        final f = pick();
        if (f == null) return null;
        grid[f.$2][f.$1] = '*';
    }
  }

  final number = (n - 1) % 25 + 1;
  final kinds = jobs.toSet().toList();
  return ArenaLevel(
    id: 'c$n',
    name: '${_districtNames[d]} $number',
    lesson: 'Jobs: ${[for (final j in kinds) _jobText(j)].join('; ')}.',
    group: _districtNames[d],
    number: number,
    rows: [for (final r in grid) r.join()],
  );
}
