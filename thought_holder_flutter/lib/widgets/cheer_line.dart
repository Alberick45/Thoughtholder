import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../utils/words.dart';

/// A changing line of encouragement. Tapping opens the task to start with;
/// with nothing to start, it shows another line.
class CheerLine extends StatefulWidget {
  final AppColors colors;
  final List<String> goals;
  final List<String> own;
  final bool cheeky;
  final VoidCallback? onOpen;
  const CheerLine({super.key, required this.colors, required this.goals, required this.own, required this.cheeky, this.onOpen});

  @override
  State<CheerLine> createState() => _CheerLineState();
}

class _CheerLineState extends State<CheerLine> {
  int _skip = 0;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const Key('cheer_line'),
      onTap: widget.onOpen ?? () => setState(() => _skip++),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(
          lineFor(DateTime.now(), goals: widget.goals, own: widget.own, cheeky: widget.cheeky, skip: _skip),
          style: appFont(color: widget.colors.gold, fontSize: 15, fontWeight: FontWeight.w600, height: 1.3),
        ),
      ),
    );
  }
}
