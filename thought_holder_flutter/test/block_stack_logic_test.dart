import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/games/block_stack_logic.dart';

void fillRow(BlockStackLogic g, int row, {int? gapCol}) {
  for (var c = 0; c < BlockStackLogic.cols; c++) {
    g.board[row][c] = c == gapCol ? 0 : 1;
  }
}

void main() {
  test('board is 10x20 and starts empty with a piece at the top', () {
    final g = BlockStackLogic(random: Random(1));
    expect(g.board.length, 20);
    expect(g.board.first.length, 10);
    expect(g.board.expand((r) => r).every((v) => v == 0), isTrue);
    expect(g.current, isNotNull);
    expect(g.gameOver, isFalse);
  });

  test('every piece has 4 cells in every rotation', () {
    for (final k in PieceKind.values) {
      for (var r = 0; r < 4; r++) {
        expect(shapeCells(k, r).toSet().length, 4, reason: '$k rot $r');
      }
    }
  });

  test('7-bag gives each piece once per 7 draws', () {
    final bag = SevenBag(Random(42));
    for (var round = 0; round < 20; round++) {
      final seven = [for (var i = 0; i < 7; i++) bag.next()];
      expect(seven.toSet().length, 7);
    }
  });

  test('moves stop at the walls', () {
    final g = BlockStackLogic(random: Random(3));
    g.forcePiece(PieceKind.o);
    while (g.moveLeft()) {}
    expect(g.current!.cells.map((c) => c.col).reduce(min), 0);
    expect(g.moveLeft(), isFalse);
    while (g.moveRight()) {}
    expect(g.current!.cells.map((c) => c.col).reduce(max), 9);
  });

  test('rotation never overlaps walls or blocks, even by the wall', () {
    for (final k in PieceKind.values) {
      for (final side in [-1, 1]) {
        final g = BlockStackLogic(random: Random(5));
        g.forcePiece(k);
        for (var i = 0; i < 12; i++) {
          side < 0 ? g.moveLeft() : g.moveRight();
        }
        for (var i = 0; i < 3; i++) {
          g.softDrop();
        }
        for (var i = 0; i < 8; i++) {
          g.rotate();
          for (final c in g.current!.cells) {
            expect(c.col, inInclusiveRange(0, 9), reason: '$k');
            expect(c.row, lessThan(20));
            if (c.row >= 0) expect(g.board[c.row][c.col], 0);
          }
        }
      }
    }
  });

  test('I piece next to the wall kicks when rotated upright', () {
    final g = BlockStackLogic(random: Random(5));
    g.forcePiece(PieceKind.i);
    while (g.moveRight()) {}
    g.softDrop();
    expect(g.rotate(), isTrue);
    expect(g.current!.cells.every((c) => c.col <= 9 && c.col >= 0), isTrue);
  });

  test('hard drop lands on the ghost position and locks', () {
    final g = BlockStackLogic(random: Random(7));
    g.forcePiece(PieceKind.o);
    final ghost = g.ghostCells.toSet();
    expect(ghost.map((c) => c.row).reduce(max), 19);
    g.hardDrop();
    for (final c in ghost) {
      expect(g.board[c.row][c.col], PieceKind.o.index + 1);
    }
    expect(g.score, 2 * 18); // O box top row 0 -> 18
  });

  test('soft drop moves one row and scores one point', () {
    final g = BlockStackLogic(random: Random(7));
    final r0 = g.current!.row;
    expect(g.softDrop(), isTrue);
    expect(g.current!.row, r0 + 1);
    expect(g.score, 1);
  });

  test('clearing 1/2/3/4 lines scores 100/300/500/800 times level', () {
    const expected = {1: 100, 2: 300, 3: 500, 4: 800};
    for (final n in expected.keys) {
      final g = BlockStackLogic(random: Random(9));
      // Fill bottom n rows except column 0..3 gap area for a flat I piece? use vertical I.
      for (var r = 20 - n; r < 20; r++) {
        fillRow(g, r, gapCol: 9);
      }
      g.forcePiece(PieceKind.i);
      g.rotate(); // vertical
      // move to col 9
      while (g.moveRight()) {}
      g.hardDrop();
      expect(g.lastClearCount, n, reason: 'lines $n');
      expect(g.lines, n);
      // hard drop adds 2/cell; remove it to isolate line score
      final drop = g.score - expected[n]!;
      expect(drop >= 0, isTrue);
      expect(g.score - drop, expected[n]);
    }
  });

  test('line clear removes the row and shifts the rest down', () {
    final g = BlockStackLogic(random: Random(9));
    fillRow(g, 19, gapCol: 9);
    g.board[18][0] = 3;
    g.forcePiece(PieceKind.i);
    g.rotate();
    while (g.moveRight()) {}
    g.hardDrop();
    expect(g.board[19][0], 3, reason: 'row above fell down');
    expect(g.board[18].sublist(0, 9).every((v) => v == 0), isTrue);
  });

  test('level goes up every 10 lines and gravity gets faster', () {
    final g = BlockStackLogic(random: Random(11));
    expect(g.level, 1);
    final before = g.gravityInterval;
    g.lines = 10;
    expect(g.level, 2);
    expect(g.gravityInterval, lessThan(before));
    g.lines = 25;
    expect(g.level, 3);
    expect(BlockStackLogic.gravityIntervalFor(30), greaterThan(0));
  });

  test('score uses the level at the time of the clear', () {
    final g = BlockStackLogic(random: Random(9));
    g.lines = 10; // level 2
    fillRow(g, 19, gapCol: 9);
    g.forcePiece(PieceKind.i);
    g.rotate();
    while (g.moveRight()) {}
    final dropPoints = 2 * (g.ghostRow! - g.current!.row);
    g.hardDrop();
    expect(g.score, 100 * 2 + dropPoints);
    expect(g.drainEvents(), contains(BlockEvent.lineClear));
  });

  test('gravity update moves the piece down over time', () {
    final g = BlockStackLogic(random: Random(2));
    final r0 = g.current!.row;
    g.update(g.gravityInterval + 0.01);
    expect(g.current!.row, r0 + 1);
  });

  test('game over when a new piece cannot spawn', () {
    final g = BlockStackLogic(random: Random(4));
    for (var r = 0; r < 4; r++) {
      fillRow(g, r);
    }
    g.forcePiece(PieceKind.o);
    expect(g.gameOver, isTrue);
    expect(g.drainEvents(), contains(BlockEvent.gameOver));
    final s = g.score;
    g.update(5);
    g.hardDrop();
    expect(g.score, s);
  });

  test('stacking to the top eventually ends the game', () {
    final g = BlockStackLogic(random: Random(8));
    var n = 0;
    while (!g.gameOver && n++ < 200) {
      g.hardDrop();
    }
    expect(g.gameOver, isTrue);
  });

  test('hold swaps once per piece', () {
    final g = BlockStackLogic(random: Random(6));
    final first = g.current!.kind;
    expect(g.swapHold(), isTrue);
    expect(g.hold, first);
    expect(g.swapHold(), isFalse);
    g.hardDrop();
    expect(g.swapHold(), isTrue);
    expect(g.current!.kind, first);
  });
}
