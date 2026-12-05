import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/app_theme.dart';
import 'package:thought_holder_flutter/services/bulk_select.dart';
import 'package:thought_holder_flutter/widgets/bulk_select_widgets.dart';

void main() {
  group('BulkSelection', () {
    test('toggle adds then removes, and never changes the old value', () {
      const empty = BulkSelection();
      final one = empty.toggle('a');
      expect(one.contains('a'), isTrue);
      expect(empty.isEmpty, isTrue);
      expect(one.toggle('a').isEmpty, isTrue);
    });

    test('select all adds what is shown and keeps earlier choices', () {
      final s = const BulkSelection().toggle('x').selectAll(['a', 'b']);
      expect(s.count, 3);
      expect(s.allSelected(['a', 'b']), isTrue);
      expect(s.allSelected(['a', 'b', 'c']), isFalse);
      expect(const BulkSelection().allSelected([]), isFalse);
    });

    test('onlyVisible drops ideas that are no longer shown, so actions never touch hidden ideas', () {
      final s = const BulkSelection().selectAll(['a', 'b', 'c']);
      expect(s.onlyVisible(['b', 'c', 'z']).ids, {'b', 'c'});
    });
  });

  group('previousBuckets (for Undo)', () {
    final thoughts = [
      {'id': '1', 'bucket': 'Work'},
      {'id': '2', 'bucket': null},
      {'id': '3', 'bucket': '  '},
      {'id': '4', 'bucket': 'Home'},
    ];
    test('remembers each idea\'s bucket; empty or missing means unsorted (null)', () {
      expect(previousBuckets(thoughts, ['1', '2', '3']), {'1': 'Work', '2': null, '3': null});
    });
    test('ignores ids that do not exist', () {
      expect(previousBuckets(thoughts, ['9']), isEmpty);
    });
  });

  test('messages read naturally for one and many', () {
    expect(bulkMovedMessage(1, 'Work'), '1 idea moved to Work');
    expect(bulkMovedMessage(3, 'Work'), '3 ideas moved to Work');
    expect(bulkTrashedMessage(2), '2 ideas moved to Trash');
  });

  group('widgets', () {
    final colors = AppColors.of('dark');
    Widget host(Widget w) => MaterialApp(home: Scaffold(body: Padding(padding: const EdgeInsets.all(8), child: w)));

    testWidgets('Move and Trash are off until something is chosen; Done always works', (tester) async {
      var moved = 0, trashed = 0, done = 0;
      Widget bar(int count) => host(BulkActionBar(
            colors: colors,
            count: count,
            allSelected: false,
            onSelectAll: () {},
            onMove: () => moved++,
            onTrash: () => trashed++,
            onCancel: () => done++,
          ));
      await tester.pumpWidget(bar(0));
      await tester.tap(find.text('Move'));
      await tester.tap(find.text('Trash'));
      await tester.tap(find.text('Done'));
      expect([moved, trashed, done], [0, 0, 1]);

      await tester.pumpWidget(bar(2));
      expect(find.text('2 selected'), findsOneWidget);
      await tester.tap(find.text('Move'));
      await tester.tap(find.text('Trash'));
      expect([moved, trashed], [1, 1]);
    });

    testWidgets('a tap on a selectable card toggles it and does not reach the card inside', (tester) async {
      var toggled = 0, inner = 0;
      await tester.pumpWidget(host(BulkSelectable(
        selected: false,
        colors: colors,
        onToggle: () => toggled++,
        child: SizedBox(height: 80, child: TextButton(onPressed: () => inner++, child: const Text('card'))),
      )));
      await tester.tap(find.text('card'));
      expect([toggled, inner], [1, 0]);
    });
  });
}
