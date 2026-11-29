import 'dart:math';

/// Pure rules for Block Stack (a falling-blocks game). No Flutter imports.

enum PieceKind { i, o, t, s, z, j, l }

/// Things that happened during the last update, so the UI can play sounds.
enum BlockEvent { lock, lineClear, levelUp, gameOver }

class Cell {
  final int row;
  final int col;
  const Cell(this.row, this.col);
  @override
  bool operator ==(Object other) =>
      other is Cell && other.row == row && other.col == col;
  @override
  int get hashCode => row * 1000 + col;
  @override
  String toString() => 'Cell($row,$col)';
}

/// Cells of each piece in its spawn rotation, inside a pieceBox x pieceBox box.
const Map<PieceKind, List<Cell>> _spawnCells = {
  PieceKind.i: [Cell(1, 0), Cell(1, 1), Cell(1, 2), Cell(1, 3)],
  PieceKind.o: [Cell(0, 0), Cell(0, 1), Cell(1, 0), Cell(1, 1)],
  PieceKind.t: [Cell(0, 1), Cell(1, 0), Cell(1, 1), Cell(1, 2)],
  PieceKind.s: [Cell(0, 1), Cell(0, 2), Cell(1, 0), Cell(1, 1)],
  PieceKind.z: [Cell(0, 0), Cell(0, 1), Cell(1, 1), Cell(1, 2)],
  PieceKind.j: [Cell(0, 0), Cell(1, 0), Cell(1, 1), Cell(1, 2)],
  PieceKind.l: [Cell(0, 2), Cell(1, 0), Cell(1, 1), Cell(1, 2)],
};

int pieceBox(PieceKind k) => k == PieceKind.i ? 4 : (k == PieceKind.o ? 2 : 3);

/// Cells of [kind] after [rot] clockwise quarter turns, relative to the piece box.
List<Cell> shapeCells(PieceKind kind, int rot) {
  final n = pieceBox(kind);
  var cells = _spawnCells[kind]!;
  for (var i = 0; i < (rot % 4 + 4) % 4; i++) {
    cells = [for (final c in cells) Cell(c.col, n - 1 - c.row)];
  }
  return cells;
}

class Piece {
  final PieceKind kind;
  final int rot;
  final int row; // top-left of the piece box
  final int col;
  const Piece(this.kind, this.rot, this.row, this.col);

  Piece copyWith({int? rot, int? row, int? col}) =>
      Piece(kind, rot ?? this.rot, row ?? this.row, col ?? this.col);

  List<Cell> get cells =>
      [for (final c in shapeCells(kind, rot)) Cell(row + c.row, col + c.col)];
}

/// Classic 7-bag: every 7 pieces contain each kind exactly once.
class SevenBag {
  final Random _random;
  final List<PieceKind> _queue = [];
  SevenBag([Random? random]) : _random = random ?? Random();

  PieceKind next() {
    if (_queue.isEmpty) {
      _queue.addAll(PieceKind.values);
      _queue.shuffle(_random);
    }
    return _queue.removeAt(0);
  }
}

class BlockStackLogic {
  static const int rows = 20;
  static const int cols = 10;
  static const List<int> lineScores = [0, 100, 300, 500, 800];

  final SevenBag _bag;

  /// 0 = empty, otherwise PieceKind.index + 1.
  final List<List<int>> board =
      List.generate(rows, (_) => List<int>.filled(cols, 0));

  Piece? current;
  late PieceKind next;
  PieceKind? hold;
  bool canHold = true;

  int score = 0;
  int lines = 0;
  int lastClearCount = 0;
  bool gameOver = false;

  double _acc = 0;
  final List<BlockEvent> _events = [];

  BlockStackLogic({Random? random}) : _bag = SevenBag(random) {
    next = _bag.next();
    _spawn();
  }

  int get level => lines ~/ 10 + 1;

  /// Seconds between gravity steps at the current level (faster each level).
  double get gravityInterval => gravityIntervalFor(level);
  static double gravityIntervalFor(int level) =>
      max(0.07, 0.8 * pow(0.85, level - 1).toDouble());

  List<BlockEvent> drainEvents() {
    final e = List<BlockEvent>.of(_events);
    _events.clear();
    return e;
  }

  bool _fits(Piece p) {
    for (final c in p.cells) {
      if (c.col < 0 || c.col >= cols || c.row >= rows) return false;
      if (c.row >= 0 && board[c.row][c.col] != 0) return false;
    }
    return true;
  }

  void _spawn([PieceKind? kind]) {
    final k = kind ?? next;
    if (kind == null) next = _bag.next();
    final p = Piece(k, 0, 0, (cols - pieceBox(k)) ~/ 2);
    current = p;
    canHold = true;
    _acc = 0;
    if (!_fits(p)) {
      gameOver = true;
      _events.add(BlockEvent.gameOver);
    }
  }

  /// Test helper: replace the falling piece with a fresh [kind] at the top.
  void forcePiece(PieceKind kind) {
    gameOver = false;
    _spawn(kind);
  }

  bool _tryMove(int dRow, int dCol) {
    final p = current;
    if (p == null || gameOver) return false;
    final moved = p.copyWith(row: p.row + dRow, col: p.col + dCol);
    if (!_fits(moved)) return false;
    current = moved;
    return true;
  }

  bool moveLeft() => _tryMove(0, -1);
  bool moveRight() => _tryMove(0, 1);

  /// Rotate (clockwise by default) with simple wall kicks.
  bool rotate({bool clockwise = true}) {
    final p = current;
    if (p == null || gameOver || p.kind == PieceKind.o) return false;
    final r = (p.rot + (clockwise ? 1 : 3)) % 4;
    const kicks = [
      [0, 0],
      [0, -1],
      [0, 1],
      [0, -2],
      [0, 2],
      [-1, 0],
      [-1, -1],
      [-1, 1]
    ];
    for (final k in kicks) {
      final cand = p.copyWith(rot: r, row: p.row + k[0], col: p.col + k[1]);
      if (_fits(cand)) {
        current = cand;
        return true;
      }
    }
    return false;
  }

  /// Moves down one row for a point. Returns false when something is in the way.
  bool softDrop() {
    if (!_tryMove(1, 0)) return false;
    score += 1;
    _acc = 0;
    return true;
  }

  /// Row the current piece would land on (for the ghost piece).
  int? get ghostRow {
    final p = current;
    if (p == null) return null;
    var g = p;
    while (_fits(g.copyWith(row: g.row + 1))) {
      g = g.copyWith(row: g.row + 1);
    }
    return g.row;
  }

  List<Cell> get ghostCells {
    final p = current;
    final g = ghostRow;
    if (p == null || g == null) return const [];
    return p.copyWith(row: g).cells;
  }

  /// Drops to the bottom and locks. Two points per row dropped.
  void hardDrop() {
    final p = current;
    if (p == null || gameOver) return;
    final g = ghostRow!;
    score += 2 * (g - p.row);
    current = p.copyWith(row: g);
    _lock();
  }

  /// Swap the falling piece with the held one (once per piece).
  bool swapHold() {
    final p = current;
    if (p == null || gameOver || !canHold) return false;
    final old = hold;
    hold = p.kind;
    if (old == null) {
      _spawn();
    } else {
      _spawn(old);
    }
    canHold = false;
    return true;
  }

  /// One gravity step: move down, or lock if resting.
  void tick() {
    if (gameOver) return;
    if (!_tryMove(1, 0)) _lock();
  }

  /// Advance time by [dt] seconds.
  void update(double dt) {
    if (gameOver) return;
    _acc += min(dt, 1.0);
    var guard = 0;
    while (_acc >= gravityInterval && !gameOver && guard++ < 10) {
      _acc -= gravityInterval;
      tick();
    }
  }

  void _lock() {
    final p = current;
    if (p == null) return;
    for (final c in p.cells) {
      if (c.row >= 0 && c.row < rows) board[c.row][c.col] = p.kind.index + 1;
    }
    _events.add(BlockEvent.lock);
    current = null;
    final cleared = _clearLines();
    lastClearCount = cleared;
    if (cleared > 0) {
      final before = level;
      score += lineScores[cleared] * before; // scored at the level it was cleared on
      lines += cleared;
      _events.add(BlockEvent.lineClear);
      if (level > before) _events.add(BlockEvent.levelUp);
    }
    _spawn();
  }

  int _clearLines() {
    var cleared = 0;
    for (var r = rows - 1; r >= 0; r--) {
      if (board[r].every((v) => v != 0)) {
        board.removeAt(r);
        board.insert(0, List<int>.filled(cols, 0));
        cleared++;
        r++; // re-check the row that dropped into this index
      }
    }
    return cleared;
  }
}
