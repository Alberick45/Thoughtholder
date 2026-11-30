import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/utils/app_toast.dart';

void main() {
  Future<void> showPlain(WidgetTester tester, double width) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(snackBarTheme: AppToast.theme(width, const Color(0xFFFFC61A))),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            // A plain SnackBar, like the 60+ places in the app that make their own.
            onPressed: () => ScaffoldMessenger.of(context)
                .showSnackBar(const SnackBar(content: Text('Moved 3 items to Unsorted. Backup created.'))),
            child: const Text('go'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('a plain SnackBar now looks like the compact toast on a phone', (tester) async {
    await showPlain(tester, 420);
    final box = tester.getRect(find.descendant(of: find.byType(SnackBar), matching: find.byType(Material)).first);
    expect(box.left, 16); // bottom-left, not full width
    expect(box.width, lessThanOrEqualTo(380));
    expect(box.bottom, lessThanOrEqualTo(900 - 80 + 1));
    expect(find.byIcon(Icons.close), findsOneWidget); // has its own X
  });

  testWidgets('and stays compact on a wide desktop window', (tester) async {
    await showPlain(tester, 1400);
    final box = tester.getRect(find.descendant(of: find.byType(SnackBar), matching: find.byType(Material)).first);
    expect(box.left, 16);
    expect(box.width, lessThanOrEqualTo(380));
    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SnackBar), findsNothing);
  });
}
