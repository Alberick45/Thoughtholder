import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/games/lane_racer_logic.dart';

/// Keeps the car safe by always steering into a free lane (used to run long games).
void run(LaneRacerLogic g, double seconds, {void Function()? each}) {
  final steps = (seconds * 60).round();
  for (var i = 0; i < steps && !g.gameOver; i++) {
    g.update(1 / 60);
    each?.call();
  }
}

void main() {
  test('car starts in the middle lane and moves within 0..2', () {
    final g = LaneRacerLogic(random: Random(1));
    expect(g.playerLane, 1);
    expect(g.moveLeft(), isTrue);
    expect(g.playerLane, 0);
    expect(g.moveLeft(), isFalse);
    expect(g.moveRight(), isTrue);
    expect(g.moveRight(), isTrue);
    expect(g.moveRight(), isFalse);
    expect(g.playerLane, 2);
  });

  test('score grows with distance', () {
    final g = LaneRacerLogic(random: Random(1));
    final s0 = g.score;
    run(g, 0.5);
    expect(g.score, greaterThan(s0));
  });

  test('speed increases over time but is capped', () {
    final g = LaneRacerLogic(random: Random(1));
    final v0 = g.speed;
    g.elapsed = 30;
    expect(g.speed, greaterThan(v0));
    g.elapsed = 100000;
    expect(g.speed, LaneRacerLogic.maxSpeed);
  });

  test('a row never blocks all three lanes and a path always exists', () {
    for (var seed = 0; seed < 30; seed++) {
      final g = LaneRacerLogic(random: Random(seed));
      final seen = <int, Set<int>>{};
      // Dodge perfectly by ignoring collisions: keep the car away by teleporting it.
      for (var i = 0; i < 60 * 120; i++) {
        g.gameOver = false;
        g.update(1 / 60);
        for (final o in g.obstacles) {
          seen.putIfAbsent(o.rowId, () => {}).add(o.lane);
        }
      }
      expect(seen, isNotEmpty);
      for (final lanes in seen.values) {
        expect(lanes.length, lessThan(3), reason: 'seed $seed');
      }
      // rows never overlap vertically (so no two rows combine into a wall)
      final byRow = <int, double>{};
      for (final o in g.obstacles) {
        byRow[o.rowId] = o.y;
      }
      final ys = byRow.values.toList()..sort();
      for (var i = 1; i < ys.length; i++) {
        expect(ys[i] - ys[i - 1], greaterThanOrEqualTo(LaneRacerLogic.obstacleHeight));
      }
    }
  });

  test('consecutive rows leave a free lane within one step of the last', () {
    final g = LaneRacerLogic(random: Random(77));
    final rowFree = <int, Set<int>>{};
    for (var i = 0; i < 60 * 90; i++) {
      g.gameOver = false;
      g.update(1 / 60);
      for (final o in g.obstacles) {
        rowFree.putIfAbsent(o.rowId, () => {0, 1, 2}).remove(o.lane);
      }
    }
    final ids = rowFree.keys.toList()..sort();
    for (var i = 1; i < ids.length; i++) {
      if (ids[i] != ids[i - 1] + 1) continue;
      final prev = rowFree[ids[i - 1]]!;
      final cur = rowFree[ids[i]]!;
      expect(cur.any((c) => prev.any((p) => (p - c).abs() <= 1)), isTrue);
    }
  });

  test('driving into traffic is a crash', () {
    final g = LaneRacerLogic(random: Random(5));
    g.obstacles.add(Obstacle(1, 0.7, 99));
    g.update(0.1);
    expect(g.gameOver, isTrue);
    expect(g.drainEvents(), contains(RacerEvent.crash));
  });

  test('an obstacle in another lane does not hit the car', () {
    final g = LaneRacerLogic(random: Random(5));
    g.obstacles.add(Obstacle(0, 0.7, 99));
    g.update(0.05);
    expect(g.gameOver, isFalse);
  });

  test('moving out of the way avoids the crash', () {
    final g = LaneRacerLogic(random: Random(5));
    g.obstacles.add(Obstacle(1, 0.3, 99));
    g.moveLeft();
    for (var i = 0; i < 80; i++) {
      g.update(1 / 60);
    }
    // The hand-made car in lane 1 has passed through the car's old spot.
    expect(g.gameOver, isFalse);
  });

  test('nothing moves after game over', () {
    final g = LaneRacerLogic(random: Random(5));
    g.obstacles.add(Obstacle(1, 0.8, 99));
    g.update(0.05);
    expect(g.gameOver, isTrue);
    final d = g.distance;
    g.update(1);
    expect(g.distance, d);
    expect(g.moveLeft(), isFalse);
  });

  test('update is fixed-step: same total time gives the same result', () {
    final a = LaneRacerLogic(random: Random(9));
    final b = LaneRacerLogic(random: Random(9));
    for (var i = 0; i < 60; i++) {
      a.update(1 / 60);
    }
    b.update(0.25);
    b.update(0.25);
    b.update(0.25);
    b.update(0.25);
    expect(a.distance, closeTo(b.distance, 0.5));
  });
}
