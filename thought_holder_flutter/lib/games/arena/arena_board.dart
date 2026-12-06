import 'package:flutter/material.dart';
import '../../app_theme.dart';
import 'arena_engine.dart';

Color arenaColour(String c) => switch (c) {
      'r' => const Color(0xFFE53935),
      'b' => const Color(0xFF1E88E5),
      'y' => const Color(0xFFFDD835),
      'g' => const Color(0xFF43A047),
      _ => const Color(0xFF9E9E9E),
    };

/// Draws the map and the robot. [frame] is one step of a run, or null to show
/// the level as it starts.
class ArenaBoard extends StatelessWidget {
  final ArenaLevel level;
  final StepFrame? frame;
  final Vehicle vehicle;
  final AppColors colors;
  const ArenaBoard({super.key, required this.level, required this.frame, required this.vehicle, required this.colors});

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: level.w / level.h,
      child: Semantics(
        label: 'Map of ${level.name}, ${level.w} by ${level.h} cells',
        child: CustomPaint(painter: _BoardPainter(level, frame, vehicle, colors)),
      ),
    );
  }
}

class _BoardPainter extends CustomPainter {
  final ArenaLevel level;
  final StepFrame? frame;
  final Vehicle vehicle;
  final AppColors colors;
  _BoardPainter(this.level, this.frame, this.vehicle, this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    final world = level.newWorld();
    final cell = size.width / level.w;
    final items = frame?.items ?? world.items;
    final crates = frame?.crates ?? world.crates;
    final rx = frame?.x ?? world.rx, ry = frame?.y ?? world.ry, dir = frame?.dir ?? world.dir;
    final held = frame == null ? null : frame!.held;
    final floor = Paint()..color = colors.card;
    final grid = Paint()
      ..color = colors.line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    Rect rect(int c, {double inset = 0}) {
      final x = c % level.w, y = c ~/ level.w;
      return Rect.fromLTWH(x * cell + inset, y * cell + inset, cell - inset * 2, cell - inset * 2);
    }

    for (var c = 0; c < level.w * level.h; c++) {
      final r = rect(c);
      canvas.drawRect(r, floor);
      canvas.drawRect(r, grid);
    }
    for (final c in world.walls) {
      canvas.drawRRect(RRect.fromRectAndRadius(rect(c, inset: 1), Radius.circular(cell * .12)), Paint()..color = colors.mute.withValues(alpha: .55));
    }
    final fin = world.finish;
    if (fin != null) {
      final r = rect(fin, inset: cell * .06);
      final half = r.width / 2;
      for (var i = 0; i < 2; i++) {
        for (var j = 0; j < 2; j++) {
          canvas.drawRect(
            Rect.fromLTWH(r.left + i * half, r.top + j * half, half, half),
            Paint()..color = (i + j).isEven ? colors.gold : colors.gold.withValues(alpha: .25),
          );
        }
      }
    }
    final mark = Paint()
      ..color = colors.mute
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final c in world.targets) {
      final r = rect(c, inset: cell * .22);
      canvas.drawLine(r.topLeft, r.bottomRight, mark);
      canvas.drawLine(r.topRight, r.bottomLeft, mark);
    }
    for (final c in world.spots) {
      final r = rect(c, inset: cell * .15);
      final dash = Paint()
        ..color = colors.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(cell * .1)), dash);
    }
    for (final e in world.bins.entries) {
      final r = rect(e.key, inset: cell * .1);
      canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(cell * .2)), Paint()..color = arenaColour(e.value));
      final lid = Rect.fromLTWH(r.left, r.top, r.width, r.height * .22);
      canvas.drawRRect(RRect.fromRectAndRadius(lid, Radius.circular(cell * .1)), Paint()..color = Colors.black.withValues(alpha: .25));
    }
    for (final c in crates) {
      final r = rect(c, inset: cell * .12);
      canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(cell * .08)), Paint()..color = const Color(0xFF8D6E63));
      final line = Paint()
        ..color = const Color(0xFF5D4037)
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke;
      canvas.drawLine(r.topLeft, r.bottomRight, line);
      canvas.drawLine(r.topRight, r.bottomLeft, line);
      canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(cell * .08)), line);
    }
    for (final e in items.entries) {
      final r = rect(e.key);
      canvas.drawCircle(r.center, cell * .24, Paint()..color = arenaColour(e.value));
      canvas.drawCircle(
          r.center,
          cell * .24,
          Paint()
            ..color = Colors.black.withValues(alpha: .35)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5);
    }

    // The robot: a body, a nose that points the way, and the parts that are fitted.
    final center = Offset((rx + .5) * cell, (ry + .5) * cell);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(dir * 3.14159265 / 2);
    final body = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: cell * .6, height: cell * .66), Radius.circular(cell * .12));
    canvas.drawRRect(body, Paint()..color = const Color(0xFF26A69A));
    canvas.drawRRect(
        body,
        Paint()
          ..color = Colors.white.withValues(alpha: .7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);
    final nose = Path()
      ..moveTo(0, -cell * .42)
      ..lineTo(-cell * .13, -cell * .24)
      ..lineTo(cell * .13, -cell * .24)
      ..close();
    canvas.drawPath(nose, Paint()..color = Colors.white);
    if (vehicle.contains(Part.plow)) {
      canvas.drawRect(Rect.fromCenter(center: Offset(0, -cell * .36), width: cell * .7, height: cell * .07), Paint()..color = const Color(0xFFFFB300));
    }
    if (vehicle.contains(Part.gripper)) {
      final arm = Paint()..color = Colors.white;
      canvas.drawRect(Rect.fromLTWH(-cell * .24, -cell * .3, cell * .07, cell * .2), arm);
      canvas.drawRect(Rect.fromLTWH(cell * .17, -cell * .3, cell * .07, cell * .2), arm);
    }
    if (vehicle.contains(Part.sensor)) {
      canvas.drawCircle(Offset(0, cell * .1), cell * .06, Paint()..color = Colors.redAccent);
    }
    if (vehicle.contains(Part.turbo)) {
      canvas.drawRect(Rect.fromCenter(center: Offset(0, cell * .34), width: cell * .5, height: cell * .06), Paint()..color = Colors.deepOrange);
    }
    canvas.restore();
    if (held != null) {
      canvas.drawCircle(center, cell * .14, Paint()..color = arenaColour(held));
    }
  }

  @override
  bool shouldRepaint(covariant _BoardPainter old) => old.frame != frame || old.level != level || old.vehicle != vehicle || old.colors != colors;
}
