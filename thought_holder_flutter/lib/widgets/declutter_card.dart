import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../utils/declutter.dart';
import 'motion.dart';

/// Today's sorting goal: a bar, how many are left and a cheer.
class DeclutterCard extends StatefulWidget {
  final AppColors colors;
  final int sorted;
  final int left;
  final bool still;

  /// Springs up a tick when the goal is reached. Only one card on screen should.
  final bool celebrate;

  /// Shows a "Sort now" button.
  final VoidCallback? onSort;

  const DeclutterCard({
    super.key,
    required this.colors,
    required this.sorted,
    required this.left,
    this.still = false,
    this.celebrate = false,
    this.onSort,
  });

  @override
  State<DeclutterCard> createState() => _DeclutterCardState();
}

class _DeclutterCardState extends State<DeclutterCard> {
  @override
  void didUpdateWidget(DeclutterCard old) {
    super.didUpdateWidget(old);
    final reachedGoal = old.sorted < declutterDaily && widget.sorted >= declutterDaily;
    final clearedPile = old.left > declutterLimit && widget.left <= declutterLimit;
    if (widget.celebrate && (reachedGoal || clearedPile)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showDoneBurst(Overlay.maybeOf(context), still: widget.still);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final shown = widget.sorted.clamp(0, declutterDaily);
    final cheer = declutterCheer(widget.sorted, widget.left);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(color: colors.card, borderRadius: BorderRadius.circular(12), border: Border.all(color: colors.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text('Tidy-up: ${widget.sorted} of $declutterDaily today · ${widget.left} waiting',
                style: appFont(color: colors.mute, fontSize: 12)),
          ),
          if (widget.onSort != null)
            TextButton(key: const Key('declutter_sort'), onPressed: widget.onSort, child: const Text('Sort now')),
        ]),
        const SizedBox(height: 4),
        TweenAnimationBuilder<double>(
          tween: Tween(end: shown / declutterDaily),
          duration: widget.still ? Duration.zero : const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
          builder: (_, v, __) => ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: v, minHeight: 8, color: colors.gold, backgroundColor: colors.line),
          ),
        ),
        const SizedBox(height: 6),
        Appear(
          key: ValueKey(cheer),
          still: widget.still,
          child: Text(cheer, style: appFont(color: colors.text, fontSize: 14, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}
