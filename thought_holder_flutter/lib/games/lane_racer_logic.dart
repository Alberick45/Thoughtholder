import 'dart:math';

/// Pure rules for Lane Racer. No Flutter imports.
///
/// The road is 1.0 tall (0 = top, 1 = bottom). Obstacles drive down it.

enum RacerEvent { move, crash, levelUp }

class Obstacle {
  final int lane;
  final int rowId; // obstacles spawned together share a row id
  double y; // top edge
  Obstacle(this.lane, this.y, this.rowId);
  double get bottom => y + LaneRacerLogic.obstacleHeight;
}

class LaneRacerLogic {
  static const int lanes = 3;
  static const double obstacleHeight = 0.14;
  static const double playerTop = 0.80;
  static const double playerHeight = 0.14;
  static const double hitForgiveness = 0.02; // shrinks both hit boxes a touch
  static const double step = 1 / 60;
  static const double minRowSpacing = 0.40; // > obstacleHeight, so rows never overlap
  static const double maxSpeed = 1.4;

  final Random _random;
  int playerLane = 1;
  final List<Obstacle> obstacles = [];
  double elapsed = 0;
  double distance = 0; // metres
  bool gameOver = false;

  double _acc = 0;
  double _sinceSpawn = 0.35; // first row appears fairly soon
  int _rowCounter = 0;
  Set<int> _prevFree = {1};
  final List<RacerEvent> _events = [];

  LaneRacerLogic({Random? random}) : _random = random ?? Random();

  int get score => distance.floor();
  int get level => 1 + score ~/ 500;
  double get speed => speedFor(elapsed);

  /// Road heights per second.
  static double speedFor(double elapsed) =>
      min(maxSpeed, 0.5 + 0.012 * elapsed);

  double get rowSpacing => max(minRowSpacing, 0.75 - speed * 0.25);

  List<RacerEvent> drainEvents() {
    final e = List<RacerEvent>.of(_events);
    _events.clear();
    return e;
  }

  bool moveLeft() => _move(-1);
  bool moveRight() => _move(1);

  bool _move(int d) {
    if (gameOver) return false;
    final n = playerLane + d;
    if (n < 0 || n >= lanes) return false;
    playerLane = n;
    _events.add(RacerEvent.move);
    return true;
  }

  /// Advance by [dt] seconds using fixed internal steps.
  void update(double dt) {
    if (gameOver) return;
    _acc += min(dt, 0.25);
    while (_acc >= step && !gameOver) {
      _acc -= step;
      _step(step);
    }
  }

  void _step(double dt) {
    final levelBefore = level;
    elapsed += dt;
    final v = speed;
    distance += v * dt * 40;
    final dy = v * dt;
    for (final o in obstacles) {
      o.y += dy;
    }
    obstacles.removeWhere((o) => o.y > 1.0);
    _sinceSpawn += dy;
    if (_sinceSpawn >= rowSpacing) {
      _sinceSpawn = 0;
      _spawnRow();
    }
    for (final o in obstacles) {
      if (o.lane == playerLane &&
          o.bottom - hitForgiveness > playerTop + hitForgiveness &&
          o.y + hitForgiveness < playerTop + playerHeight - hitForgiveness) {
        gameOver = true;
        _events.add(RacerEvent.crash);
        return;
      }
    }
    if (level > levelBefore) _events.add(RacerEvent.levelUp);
  }

  void _spawnRow() {
    // The free lane must be reachable (within one lane) from the previous row's free lanes.
    final reachable = <int>[
      for (var l = 0; l < lanes; l++)
        if (_prevFree.any((f) => (f - l).abs() <= 1)) l
    ];
    final free = reachable[_random.nextInt(reachable.length)];
    final others = [
      for (var l = 0; l < lanes; l++)
        if (l != free) l
    ];
    final blockBoth = _random.nextDouble() < min(0.7, 0.25 + elapsed * 0.01);
    final blocked = blockBoth
        ? others
        : (_random.nextBool()
            ? [others[_random.nextInt(others.length)]]
            : <int>[]);
    final id = _rowCounter++;
    for (final l in blocked) {
      obstacles.add(Obstacle(l, -obstacleHeight, id));
    }
    _prevFree = {
      for (var l = 0; l < lanes; l++)
        if (!blocked.contains(l)) l
    };
  }
}
