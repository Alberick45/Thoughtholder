import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../utils/words.dart';

/// A changing line of encouragement. Tap it for another one.
class CheerLine extends StatefulWidget {
  final AppColors colors;
  final List<String> goals;
  final List<String> own;
  final bool cheeky;
  const CheerLine({super.key, required this.colors, required this.goals, required this.own, required this.cheeky});

  @override
  State<CheerLine> createState() => _CheerLineState();
}

class _CheerLineState extends State<CheerLine> {
  int _skip = 0;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const Key('cheer_line'),
      onTap: () => setState(() => _skip++),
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
