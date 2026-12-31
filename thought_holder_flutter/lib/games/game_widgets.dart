import 'package:flutter/material.dart';
import '../app_theme.dart';
import '../utils/pointer_style.dart';

/// Shared building blocks so the profile, trivia and sort game look alike.

class GameCard extends StatelessWidget {
  final AppColors colors;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? accent;
  final VoidCallback? onTap;
  const GameCard({
    super.key,
    required this.colors,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.accent,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final border = accent == null ? colors.line : accent!.withValues(alpha: .55);
    final light = colors.brightness == Brightness.light;
    final body = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
        // Lit from the top left, like a real card.
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(
                accent?.withValues(alpha: .14) ?? Colors.white.withValues(alpha: light ? .5 : .045), colors.card),
            colors.card,
          ],
        ),
        // A tight contact shadow plus a wide soft one.
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: light ? .07 : .28), blurRadius: 3, offset: const Offset(0, 1)),
          BoxShadow(color: Colors.black.withValues(alpha: light ? .08 : .24), blurRadius: 18, offset: const Offset(0, 8)),
        ],
      ),
      child: child,
    );
    if (onTap == null) return body;
    return Material(
      color: Colors.transparent,
      child: InkWell(
          borderRadius: BorderRadius.circular(18),
          mouseCursor: PointerStyle.hover,
          onTap: onTap,
          child: body),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final AppColors colors;
  final String text;
  final String? trailing;
  const SectionTitle(this.text, {super.key, required this.colors, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
      child: Row(children: [
        Expanded(
          child: Text(text.toUpperCase(),
              style: appFont(color: colors.mute, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
        ),
        if (trailing != null)
          Text(trailing!, style: appFont(color: colors.gold, fontSize: 12, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

class StatPill extends StatelessWidget {
  final AppColors colors;
  final IconData icon;
  final String value;
  final String label;
  final Color? tint;
  const StatPill({super.key, required this.colors, required this.icon, required this.value, required this.label, this.tint});

  @override
  Widget build(BuildContext context) {
    final c = tint ?? colors.gold;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.withValues(alpha: .3)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: c, size: 20),
        const SizedBox(width: 8),
        Flexible(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: appFont(color: colors.text, fontSize: 16, fontWeight: FontWeight.w800, height: 1.1)),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: appFont(color: colors.mute, fontSize: 11, height: 1.1)),
          ]),
        ),
      ]),
    );
  }
}

class Tag extends StatelessWidget {
  final String text;
  final Color color;
  const Tag(this.text, {super.key, required this.color});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .15),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(text, style: appFont(color: color, fontSize: 11, fontWeight: FontWeight.w700, height: 1.1)),
      );
}

class HeartsRow extends StatelessWidget {
  final int lives;
  final int max;
  final AppColors colors;

  /// A loose half heart, shown as a half-filled heart after the whole ones.
  final bool half;
  const HeartsRow({super.key, required this.lives, required this.max, required this.colors, this.half = false});
  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < max; i++)
            Padding(
              padding: const EdgeInsets.only(left: 2),
              child: i == lives && half
                  ? Stack(alignment: Alignment.center, children: [
                      Icon(Icons.favorite_border, size: 20, color: colors.line),
                      ClipRect(
                        clipper: _LeftHalf(),
                        child: Icon(Icons.favorite, size: 20, color: colors.bad),
                      ),
                    ])
                  : Icon(i < lives ? Icons.favorite : Icons.favorite_border,
                      size: 20, color: i < lives ? colors.bad : colors.line),
            ),
        ],
      );
}

class _LeftHalf extends CustomClipper<Rect> {
  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width / 2, size.height);
  @override
  bool shouldReclip(covariant CustomClipper<Rect> oldClipper) => false;
}

/// A row of equal segments, e.g. 5 questions in a level.
class SegmentedProgress extends StatelessWidget {
  final int total;
  final int done;
  final AppColors colors;
  final Color? fill;
  const SegmentedProgress({super.key, required this.total, required this.done, required this.colors, this.fill});
  @override
  Widget build(BuildContext context) => Row(children: [
        for (var i = 0; i < total; i++)
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              height: 6,
              margin: EdgeInsets.only(right: i == total - 1 ? 0 : 5),
              decoration: BoxDecoration(
                color: i < done ? (fill ?? colors.gold) : colors.line,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
      ]);
}

class ThinBar extends StatelessWidget {
  final double value;
  final Color color;
  final AppColors colors;
  final double height;
  const ThinBar({super.key, required this.value, required this.color, required this.colors, this.height = 7});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: LinearProgressIndicator(
          value: value.clamp(0.0, 1.0),
          minHeight: height,
          backgroundColor: colors.line,
          valueColor: AlwaysStoppedAnimation(color),
        ),
      );
}

Color tierColor(String tier, AppColors colors) {
  switch (tier) {
    case 'easy':
      return colors.ok;
    case 'medium':
      return const Color(0xFF4FC3F7);
    case 'hard':
      return const Color(0xFFFFA726);
    default:
      return const Color(0xFFBA68C8);
  }
}
