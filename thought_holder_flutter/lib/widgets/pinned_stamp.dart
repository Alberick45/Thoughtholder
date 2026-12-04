import 'package:flutter/material.dart';

/// Makes "this idea is on the board" impossible to miss: the card goes grey and
/// a red "PINNED" stamp is written diagonally across it. Taps pass straight
/// through, so the card still works exactly as before.
class PinnedStamp extends StatelessWidget {
  final bool pinned;
  final Widget child;
  final double radius;
  const PinnedStamp({super.key, required this.pinned, required this.child, this.radius = 16});

  @override
  Widget build(BuildContext context) {
    if (!pinned) return child;
    return Semantics(
      label: 'Pinned to the board',
      child: Stack(children: [
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: Container(
                color: const Color(0xFF9E9E9E).withValues(alpha: .38),
                alignment: Alignment.center,
                child: Transform.rotate(
                  angle: -0.30,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .15),
                      border: Border.all(color: const Color(0xFFE53935), width: 3),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'PINNED',
                      style: TextStyle(
                        color: Color(0xFFE53935),
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 4,
                        height: 1.15,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
