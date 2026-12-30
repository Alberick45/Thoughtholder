import 'package:flutter/material.dart';

/// Long text a little at a time: each "More" shows a few more lines.
class MoreText extends StatefulWidget {
  final String text;
  final TextStyle style;
  final int lines;
  final int step;
  const MoreText(this.text, {super.key, required this.style, this.lines = 3, this.step = 4});

  @override
  State<MoreText> createState() => _MoreTextState();
}

class _MoreTextState extends State<MoreText> {
  int _extra = 0;

  @override
  void didUpdateWidget(MoreText old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) _extra = 0;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final shown = widget.lines + _extra;
      final painter = TextPainter(
        text: TextSpan(text: widget.text, style: DefaultTextStyle.of(context).style.merge(widget.style)),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: shown,
      )..layout(maxWidth: box.maxWidth);
      final cut = painter.didExceedMaxLines;
      painter.dispose();
      Widget link(String label, VoidCallback onTap) => TextButton(
            onPressed: onTap,
            style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4), visualDensity: VisualDensity.compact),
            child: Text(label),
          );
      return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(widget.text, style: widget.style, maxLines: shown, overflow: TextOverflow.ellipsis),
        if (cut || _extra > 0)
          Wrap(spacing: 4, children: [
            if (cut) link('More', () => setState(() => _extra += widget.step)),
            if (_extra > 0) link('Less', () => setState(() => _extra = 0)),
          ]),
      ]);
    });
  }
}
