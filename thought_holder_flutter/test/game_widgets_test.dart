import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/app_theme.dart';
import 'package:thought_holder_flutter/games/game_widgets.dart';

void main() {
  const colors = AppColors.dark;

  Widget host(Widget child) => MaterialApp(
        home: Scaffold(
          backgroundColor: colors.bg,
          body: Padding(padding: const EdgeInsets.all(16), child: SingleChildScrollView(child: child)),
        ),
      );

  testWidgets('game widgets lay out at a narrow phone width without overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host(Column(children: [
      GameCard(
        colors: colors,
        accent: colors.gold,
        child: Column(children: [
          Row(children: [
            const Tag('medium', color: Colors.lightBlue),
            const Spacer(),
            HeartsRow(lives: 2, max: 3, colors: colors),
          ]),
          const SizedBox(height: 12),
          SegmentedProgress(total: 5, done: 2, colors: colors),
          ThinBar(value: .4, color: colors.ok, colors: colors),
        ]),
      ),
      Row(children: [
        Expanded(child: StatPill(colors: colors, icon: Icons.monetization_on, value: '12345', label: 'Coins')),
        const SizedBox(width: 10),
        Expanded(child: StatPill(colors: colors, icon: Icons.favorite, value: '120', label: '90 short')),
      ]),
      SectionTitle('Achievements', colors: colors, trailing: '3 / 18'),
    ])));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('ACHIEVEMENTS'), findsOneWidget);
    expect(find.byIcon(Icons.favorite), findsWidgets);
  });

  test('tier colours are distinct per tier', () {
    final cs = ['easy', 'medium', 'hard', 'extreme'].map((t) => tierColor(t, colors)).toSet();
    expect(cs.length, 4);
  });
}
