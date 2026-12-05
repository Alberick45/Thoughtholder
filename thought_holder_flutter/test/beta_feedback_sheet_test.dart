import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/app_theme.dart';
import 'package:thought_holder_flutter/widgets/beta_feedback_sheet.dart';

void main() {
  testWidgets('Send stays disabled until a feeling is picked, then enables', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: BetaFeedbackSheet(colors: AppColors.of('dark'))),
    ));

    FilledButton send() => tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Send to the team'));
    expect(send().onPressed, isNull);

    await tester.tap(find.text('Broken'));
    await tester.pump();
    expect(send().onPressed, isNotNull);
  });

  testWidgets('the privacy line is always on screen', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: BetaFeedbackSheet(colors: AppColors.of('dark'))),
    ));
    expect(find.textContaining('Your thoughts are never attached'), findsOneWidget);
  });
}
