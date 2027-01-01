import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/app_theme.dart';
import 'package:thought_holder_flutter/utils/declutter.dart';
import 'package:thought_holder_flutter/utils/next_action.dart';
import 'package:thought_holder_flutter/widgets/declutter_card.dart';

void main() {
  test('what leaves the pile is counted, and Undo takes it back off', () {
    var today = sortedAfter({}, {'a', 'b', 'c'}, {'b', 'c'}, {'a', 'b', 'c'});
    expect(today, {'a'});
    today = sortedAfter(today, {'b', 'c'}, {'a', 'b', 'c'}, {'a', 'b', 'c'}); // undo
    expect(today, isEmpty);
    // One that vanished altogether (not filed or trashed) does not count.
    expect(sortedAfter({}, {'a', 'b'}, {'b'}, {'b'}), isEmpty);
  });

  test('the cheer counts down to the goal and beyond', () {
    expect(declutterCheer(0, 640), contains('Sort 10 today'));
    expect(declutterCheer(1, 639), startsWith('9 more to go'));
    expect(declutterCheer(9, 631), startsWith('1 more to go'));
    expect(declutterCheer(10, 630), startsWith('Goal reached'));
    expect(declutterCheer(12, 628), contains('2 past your goal'));
    expect(declutterCheer(3, 30), contains('under control'));
  });

  test('only chosen projects are goals; before choosing, all are', () {
    final buckets = [
      {'name': 'Fitness', 'kind': 'project'},
      {'name': 'Old stuff', 'kind': 'project'},
    ];
    expect(goalBuckets(buckets, null), hasLength(2));
    expect([for (final b in goalBuckets(buckets, {'fitness'})) b['name']], ['Fitness']);
  });

  testWidgets('reaching the goal springs up a tick', (tester) async {
    Widget card(int sorted) => MaterialApp(
        home: Scaffold(
            body: DeclutterCard(colors: AppColors.of('dark'), sorted: sorted, left: 100, celebrate: true)));
    await tester.pumpWidget(card(9));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_rounded), findsNothing);
    await tester.pumpWidget(card(10));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(find.textContaining('Goal reached'), findsOneWidget);
    await tester.pumpAndSettle();
  });
}
