import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../settings_service.dart';

/// Motion used across the app. All of it stops when "Reduce animations" or the
/// device's own setting asks for it.
bool reduceMotion(BuildContext context, SettingsService? settings) =>
    settings?.reduceAnimations == true || (MediaQuery.maybeOf(context)?.disableAnimations ?? false);

/// Rises and fades in once, when first shown.
class Appear extends StatelessWidget {
  final Widget child;
  final bool still;
  const Appear({super.key, required this.child, this.still = false});

  @override
  Widget build(BuildContext context) {
    if (still) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 12 * (1 - t)), child: child),
      ),
    );
  }
}

/// A tick that springs up with a ring and a few sparks, to mark something done.
/// With [still] it only fades, so the confirmation is not lost.
void showDoneBurst(OverlayState? overlay, {Color color = const Color(0xFF34D399), bool still = false}) {
  if (overlay == null || !overlay.mounted) return;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => Positioned.fill(
      child: IgnorePointer(child: Center(child: _DoneBurst(color: color, still: still, onEnd: () => entry.remove()))),
    ),
  );
  overlay.insert(entry);
}

class _DoneBurst extends StatefulWidget {
  final Color color;
  final bool still;
  final VoidCallback onEnd;
  const _DoneBurst({required this.color, required this.still, required this.onEnd});

  @override
  State<_DoneBurst> createState() => _DoneBurstState();
}

class _DoneBurstState extends State<_DoneBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: Duration(milliseconds: widget.still ? 450 : 700));

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(widget.onEnd);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final t = _c.value;
          final fade = t < 0.7 ? 1.0 : 1 - (t - 0.7) / 0.3;
          final pop = widget.still ? 1.0 : Curves.easeOutBack.transform(math.min(1, t / 0.45));
          return Opacity(
            opacity: fade.clamp(0, 1),
            child: CustomPaint(
              painter: _RingPainter(widget.color, widget.still ? 0 : t),
              child: SizedBox(
                width: 180,
                height: 180,
                child: Center(
                  child: Transform.scale(
                    scale: pop,
                    child: Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        color: widget.color,
                        shape: BoxShape.circle,
                        boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 18, offset: Offset(0, 8))],
                      ),
                      child: const Icon(Icons.check_rounded, color: Colors.white, size: 52),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
}

class _RingPainter extends CustomPainter {
  final Color color;
  final double t;
  _RingPainter(this.color, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    if (t == 0) return;
    final centre = size.center(Offset.zero);
    final out = Curves.easeOutCubic.transform(t);
    canvas.drawCircle(
        centre,
        42 + 44 * out,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4 * (1 - out)
          ..color = color.withValues(alpha: (1 - out)));
    final spark = Paint()..color = color.withValues(alpha: 1 - t);
    for (var i = 0; i < 10; i++) {
      final a = i * math.pi / 5;
      canvas.drawCircle(centre + Offset(math.cos(a), math.sin(a)) * (46 + 40 * out), 4 * (1 - t) + 1, spark);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.t != t || old.color != color;
}
