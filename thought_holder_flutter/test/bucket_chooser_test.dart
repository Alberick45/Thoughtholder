import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/app_theme.dart';
import 'package:thought_holder_flutter/services/bucket_suggester.dart';
import 'package:thought_holder_flutter/widgets/bucket_chooser.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    required List<BucketSuggestion> suggestions,
    List<String> buckets = const ['Work', 'Health', 'Groceries'],
    required ValueChanged<String> onPick,
    VoidCallback? onNew,
  }) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        backgroundColor: AppColors.dark.bg,
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: BucketChooser(
            colors: AppColors.dark,
            suggestions: suggestions,
            buckets: buckets,
            onPick: onPick,
            onCreateNew: onNew ?? () {},
          ),
        ),
      ),
    ));
    await tester.pump();
  }

  testWidgets('shows best matches first and hides the long list', (tester) async {
    await pump(tester, onPick: (_) {}, suggestions: const [
      BucketSuggestion('Groceries', reason: 'Matches "milk"', score: 4),
      BucketSuggestion('Hobby', isNew: true, reason: 'New bucket', score: .5),
    ]);
    expect(find.text('BEST MATCHES'), findsOneWidget);
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('Create "Hobby"'), findsOneWidget);
    expect(find.text('Matches "milk"'), findsOneWidget);
    // the other buckets are tucked away, not competing for attention
    expect(find.text('Work'), findsNothing);
    expect(find.text('Other buckets (3)'), findsOneWidget);
  });

  testWidgets('one tap on a suggestion picks it', (tester) async {
    String? picked;
    await pump(tester,
        onPick: (n) => picked = n,
        suggestions: const [BucketSuggestion('Groceries', reason: 'Similar to what is in it', score: 2)]);
    await tester.tap(find.text('Groceries'));
    expect(picked, 'Groceries');
  });

  testWidgets('a new-bucket suggestion hands back the suggested name', (tester) async {
    String? picked;
    await pump(tester,
        onPick: (n) => picked = n,
        suggestions: const [BucketSuggestion('Hobby', isNew: true, reason: 'New bucket', score: .5)]);
    await tester.tap(find.text('Create "Hobby"'));
    expect(picked, 'Hobby');
  });

  testWidgets('"Other buckets" reveals everything and search narrows it', (tester) async {
    String? picked;
    await pump(tester,
        onPick: (n) => picked = n,
        suggestions: const [BucketSuggestion('Groceries', reason: 'x', score: 2)]);
    await tester.tap(find.text('Other buckets (3)'));
    await tester.pump();
    expect(find.text('Work'), findsOneWidget);
    expect(find.text('Health'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'hea');
    await tester.pump();
    expect(find.text('Health'), findsOneWidget);
    expect(find.text('Work'), findsNothing);

    await tester.tap(find.text('Health'));
    expect(picked, 'Health');
  });

  testWidgets('with no suggestions the full list is shown straight away', (tester) async {
    await pump(tester, onPick: (_) {}, suggestions: const []);
    expect(find.text('BEST MATCHES'), findsNothing);
    expect(find.text('Work'), findsOneWidget);
    expect(find.text('Hide other buckets'), findsOneWidget);
  });

  testWidgets('New button calls onCreateNew', (tester) async {
    var created = 0;
    await pump(tester, onPick: (_) {}, onNew: () => created++, suggestions: const []);
    await tester.tap(find.text('New'));
    expect(created, 1);
  });
}
