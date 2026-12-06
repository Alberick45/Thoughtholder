import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'arena_board.dart' show arenaColour;
import 'arena_engine.dart';

/// A tilted, 3D-looking view of the same map. No 3D engine: every shape is a
/// few flat faces drawn back to front, so it runs the same on phone and desktop.
/// [turns] rotates the board by quarter turns.
class ArenaBoardIso extends StatelessWidget {
  final ArenaLevel level;
  final StepFrame? frame;
  final Vehicle vehicle;
  final int turns;
  const ArenaBoardIso({super.key, required this.level, required this.frame, required this.vehicle, required this.turns});

  /// Width to height of the drawing, so the board always fits without clipping.
  static double aspect(ArenaLevel l, int turns) {
    final (rw, rh) = turns.isOdd ? (l.h, l.w) : (l.w, l.h);
    // tile width 1 -> diamond is (rw+rh)/2 wide, (rw+rh)/4 tall, plus walls and slab.
    final width = (rw + rh) / 2;
    final height = (rw + rh) / 4 + _wallHeight + _slab;
    return width / height;
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: aspect(level, turns),
      child: Semantics(
        label: 'Tilted 3D map of ${level.name}, ${level.w} by ${level.h} cells',
        child: CustomPaint(painter: _IsoPainter(level, frame, vehicle, turns)),
      ),
    );
  }
}

const double _wallHeight = .75; // in tile widths
const double _slab = .12;

class _Draw {
  final double depth;
  final void Function() paint;
  _Draw(this.depth, this.paint);
}

class _IsoPainter extends CustomPainter {
  final ArenaLevel level;
  final StepFrame? frame;
  final Vehicle vehicle;
  final int turns;
  _IsoPainter(this.level, this.frame, this.vehicle, this.turns);

  late Canvas _c;
  late double _tw; // tile width on screen
  late double _ox, _oy; // where grid (0,0) lands
  late double _rw, _rh;

  // ---- projection ----------------------------------------------------

  /// Rotate a point of the original grid into the view.
  (double, double) _rot(double x, double y) {
    var px = x, py = y;
    var w = level.w.toDouble(), h = level.h.toDouble();
    for (var i = 0; i < turns % 4; i++) {
      final nx = h - py, ny = px;
      px = nx;
      py = ny;
      final t = w;
      w = h;
      h = t;
    }
    return (px, py);
  }

  Offset _p(double x, double y, [double z = 0]) {
    final (rx, ry) = _rot(x, y);
    return Offset(_ox + (rx - ry) * _tw / 2, _oy + (rx + ry) * _tw / 4 - z * _tw);
  }

  Path _poly(List<Offset> pts) {
    final p = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final o in pts.skip(1)) {
      p.lineTo(o.dx, o.dy);
    }
    return p..close();
  }

  Color _shade(Color c, double f) => Color.fromARGB(
        (c.a * 255).round(),
        (c.r * 255 * f).clamp(0, 255).round(),
        (c.g * 255 * f).clamp(0, 255).round(),
        (c.b * 255 * f).clamp(0, 255).round(),
      );

  /// A box over the grid rectangle [x0,x1] x [y0,y1] from height z0 to z1.
  void _box(double x0, double y0, double x1, double y1, double z0, double z1, Color color, {double outline = .0}) {
    final (ax, ay) = _rot(x0, y0);
    final (bx, by) = _rot(x1, y1);
    final rx0 = math.min(ax, bx), rx1 = math.max(ax, bx), ry0 = math.min(ay, by), ry1 = math.max(ay, by);
    Offset q(double rx, double ry, double z) => Offset(_ox + (rx - ry) * _tw / 2, _oy + (rx + ry) * _tw / 4 - z * _tw);
    final top = _poly([q(rx0, ry0, z1), q(rx1, ry0, z1), q(rx1, ry1, z1), q(rx0, ry1, z1)]);
    final right = _poly([q(rx1, ry0, z1), q(rx1, ry1, z1), q(rx1, ry1, z0), q(rx1, ry0, z0)]);
    final left = _poly([q(rx0, ry1, z1), q(rx1, ry1, z1), q(rx1, ry1, z0), q(rx0, ry1, z0)]);
    _c.drawPath(right, Paint()..color = _shade(color, .6));
    _c.drawPath(left, Paint()..color = _shade(color, .8));
    _c.drawPath(top, Paint()..color = color);
    if (outline > 0) {
      final line = Paint()
        ..color = Colors.black.withValues(alpha: .35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = outline;
      _c.drawPath(top, line);
    }
  }

  /// A box centred at a point, sized along the robot's front [f] and side.
  void _oriented(double cx, double cy, (int, int) f, double ahead, double halfF, double halfS, double z0, double z1, Color color) {
    final sx = -f.$2, sy = f.$1;
    final mx = cx + f.$1 * ahead + 0, my = cy + f.$2 * ahead;
    final ex = f.$1.abs() * halfF + sx.abs() * halfS;
    final ey = f.$2.abs() * halfF + sy.abs() * halfS;
    _box(mx - ex, my - ey, mx + ex, my + ey, z0, z1, color);
  }

  // ---- paint ---------------------------------------------------------

  @override
  void paint(Canvas canvas, Size size) {
    _c = canvas;
    final world = level.newWorld();
    _rw = turns.isOdd ? level.h.toDouble() : level.w.toDouble();
    _rh = turns.isOdd ? level.w.toDouble() : level.h.toDouble();
    _tw = size.width / ((_rw + _rh) / 2);
    _ox = _rh * _tw / 2;
    _oy = _wallHeight * _tw;

    final items = frame?.items ?? world.items;
    final crates = frame?.crates ?? world.crates;
    final rx = frame?.x ?? world.rx, ry = frame?.y ?? world.ry, dir = frame?.dir ?? world.dir;
    final held = frame?.held;

    const slabColour = Color(0xFF2B2B30);
    const floorA = Color(0xFFD6CEBA);
    const floorB = Color(0xFFCBC2AB);

    // Board slab: the thickness under the edge.
    final corners = [_p(0, 0), _p(level.w.toDouble(), 0), _p(level.w.toDouble(), level.h.toDouble()), _p(0, level.h.toDouble())];
    final bottom = corners.reduce((a, b) => a.dy > b.dy ? a : b);
    final leftC = corners.reduce((a, b) => a.dx < b.dx ? a : b);
    final rightC = corners.reduce((a, b) => a.dx > b.dx ? a : b);
    final d = _slab * _tw;
    canvas.drawPath(_poly([leftC, bottom, bottom + Offset(0, d), leftC + Offset(0, d)]), Paint()..color = _shade(slabColour, .8));
    canvas.drawPath(_poly([bottom, rightC, rightC + Offset(0, d), bottom + Offset(0, d)]), Paint()..color = _shade(slabColour, .6));

    // Floor.
    final grid = Paint()
      ..color = Colors.black.withValues(alpha: .18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var y = 0; y < level.h; y++) {
      for (var x = 0; x < level.w; x++) {
        final tile = _poly([_p(x.toDouble(), y.toDouble()), _p(x + 1.0, y.toDouble()), _p(x + 1.0, y + 1.0), _p(x.toDouble(), y + 1.0)]);
        canvas.drawPath(tile, Paint()..color = (x + y).isEven ? floorA : floorB);
        canvas.drawPath(tile, grid);
      }
    }

    // Marks lying on the floor.
    Path cellPath(int c, {double inset = 0}) {
      final x = (c % level.w).toDouble(), y = (c ~/ level.w).toDouble();
      return _poly([_p(x + inset, y + inset), _p(x + 1 - inset, y + inset), _p(x + 1 - inset, y + 1 - inset), _p(x + inset, y + 1 - inset)]);
    }

    final fin = world.finish;
    if (fin != null) {
      final x = (fin % level.w).toDouble(), y = (fin ~/ level.w).toDouble();
      for (var i = 0; i < 2; i++) {
        for (var j = 0; j < 2; j++) {
          final x0 = x + .08 + i * .42, y0 = y + .08 + j * .42;
          canvas.drawPath(
            _poly([_p(x0, y0), _p(x0 + .42, y0), _p(x0 + .42, y0 + .42), _p(x0, y0 + .42)]),
            Paint()..color = (i + j).isEven ? const Color(0xFFC8532B) : const Color(0xFFF2E8D5),
          );
        }
      }
    }
    for (final c in world.targets) {
      final x = (c % level.w).toDouble(), y = (c ~/ level.w).toDouble();
      final cross = Paint()
        ..color = const Color(0xFF6B6455)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(_p(x + .22, y + .22), _p(x + .78, y + .78), cross);
      canvas.drawLine(_p(x + .78, y + .22), _p(x + .22, y + .78), cross);
    }
    for (final c in world.spots) {
      canvas.drawPath(
        cellPath(c, inset: .14),
        Paint()
          ..color = const Color(0xFFB8860B)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }

    // Everything that stands up, drawn back to front.
    final draws = <_Draw>[];
    double depthOf(double x, double y) {
      final (a, b) = _rot(x, y);
      return a + b;
    }

    for (final c in world.walls) {
      final x = (c % level.w).toDouble(), y = (c ~/ level.w).toDouble();
      draws.add(_Draw(depthOf(x + .5, y + .5), () => _box(x, y, x + 1, y + 1, 0, _wallHeight, const Color(0xFF55555C), outline: 1)));
    }
    for (final e in world.bins.entries) {
      final x = (e.key % level.w).toDouble(), y = (e.key ~/ level.w).toDouble();
      final colour = arenaColour(e.value);
      draws.add(_Draw(depthOf(x + .5, y + .5), () {
        _box(x + .12, y + .12, x + .88, y + .88, 0, .55, colour);
        _box(x + .08, y + .08, x + .92, y + .92, .55, .66, _shade(colour, .55));
      }));
    }
    for (final c in crates) {
      final x = (c % level.w).toDouble(), y = (c ~/ level.w).toDouble();
      draws.add(_Draw(depthOf(x + .5, y + .5), () {
        _box(x + .1, y + .1, x + .9, y + .9, 0, .62, const Color(0xFF9C7B5B), outline: 1.2);
        final plank = Paint()
          ..color = const Color(0xFF5D4630)
          ..strokeWidth = 2;
        _c.drawLine(_p(x + .1, y + .1, .62), _p(x + .9, y + .9, .62), plank);
        _c.drawLine(_p(x + .9, y + .1, .62), _p(x + .1, y + .9, .62), plank);
      }));
    }
    for (final e in items.entries) {
      final x = (e.key % level.w).toDouble(), y = (e.key ~/ level.w).toDouble();
      draws.add(_Draw(depthOf(x + .5, y + .5), () => _ball(x + .5, y + .5, .0, .24, arenaColour(e.value))));
    }

    // The robot.
    const fronts = [(0, -1), (1, 0), (0, 1), (-1, 0)];
    final f = fronts[dir];
    final cx = rx + .5, cy = ry + .5;
    draws.add(_Draw(depthOf(cx, cy) + .01, () {
      // Shadow.
      _c.drawPath(_poly([_p(cx - .34, cy - .34), _p(cx + .34, cy - .34), _p(cx + .34, cy + .34), _p(cx - .34, cy + .34)]),
          Paint()..color = Colors.black.withValues(alpha: .22));
      if (vehicle.contains(Part.turbo)) {
        _oriented(cx, cy, f, -.36, .05, .26, .08, .26, const Color(0xFFE64A19));
      }
      _oriented(cx, cy, f, 0, .3, .26, .06, .36, const Color(0xFF1F8F83));
      _oriented(cx, cy, f, -.02, .24, .2, .36, .44, const Color(0xFF2FB5A5));
      // Headlight on the nose.
      _oriented(cx, cy, f, .27, .03, .12, .22, .3, const Color(0xFF9CFFD6));
      if (vehicle.contains(Part.plow)) {
        _oriented(cx, cy, f, .42, .05, .4, .06, .3, const Color(0xFFFFB300));
      }
      if (vehicle.contains(Part.gripper)) {
        final (sx, sy) = (-f.$2.toDouble(), f.$1.toDouble());
        for (final side in const [-1.0, 1.0]) {
          _oriented(cx + sx * side * .17, cy + sy * side * .17, f, .3, .14, .035, .2, .28, const Color(0xFFEEEEEE));
        }
      }
      if (vehicle.contains(Part.sensor)) {
        _oriented(cx, cy, f, -.12, .03, .03, .44, .7, const Color(0xFF9E9E9E));
        _ball(cx + f.$1 * -.12, cy + f.$2 * -.12, .72, .07, const Color(0xFFFF5252));
      }
      if (held != null) {
        _ball(cx, cy, .52, .13, arenaColour(held));
      }
    }));

    draws.sort((a, b) => a.depth.compareTo(b.depth));
    for (final dr in draws) {
      dr.paint();
    }
  }

  /// A shaded ball standing at (x, y), [z] tile-heights off the floor.
  void _ball(double x, double y, double z, double r, Color colour) {
    final centre = _p(x, y, z + r);
    final radius = r * _tw;
    _c.drawOval(
      Rect.fromCenter(center: _p(x, y, z), width: radius * 2, height: radius),
      Paint()..color = Colors.black.withValues(alpha: .25),
    );
    _c.drawCircle(centre, radius, Paint()..color = _shade(colour, .8));
    _c.drawCircle(centre.translate(-radius * .25, -radius * .3), radius * .6, Paint()..color = colour);
    _c.drawCircle(centre.translate(-radius * .35, -radius * .4), radius * .22, Paint()..color = Colors.white.withValues(alpha: .6));
  }

  @override
  bool shouldRepaint(covariant _IsoPainter old) =>
      old.frame != frame || old.level != level || old.vehicle != vehicle || old.turns != turns;
}
