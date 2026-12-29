import 'package:flutter/material.dart';

import '../app_theme.dart';

/// Panels are a bottom sheet on a narrow screen and sit at the side on a wide one.
const double widePanelFrom = 840;
const double sidePanelWidth = 340;

bool isWideScreen(BuildContext context) => MediaQuery.sizeOf(context).width >= widePanelFrom;

/// [child] stays visible and usable while [panel] is open beside it.
class PanelLayout extends StatelessWidget {
  final Widget child;
  final Widget? panel;
  final AppColors colors;
  const PanelLayout({super.key, required this.child, required this.panel, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(child: child),
      if (panel != null)
        Container(
          key: const Key('side_panel'),
          width: sidePanelWidth,
          decoration: BoxDecoration(border: Border(left: BorderSide(color: colors.line))),
          child: Material(
            color: colors.card,
            child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: panel),
          ),
        ),
    ]);
  }
}

Future<void> showPanelSheet(BuildContext context, Color color, Widget Function(VoidCallback close) panel) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: color,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(padding: const EdgeInsets.all(16), child: panel(() => Navigator.pop(sheet))),
    ),
  );
}
