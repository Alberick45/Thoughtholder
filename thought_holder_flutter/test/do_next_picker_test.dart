import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/utils/do_next_picker.dart';

void main() {
  group('DoNextPicker', () {
    final tasks = [
      {'id': 'q', 'time_val': 'Quick', 'when_val': 'Today', 'sort_state': 'filed'},
      {'id': 'm', 'time_val': 'Medium', 'when_val': 'Soon', 'sort_state': 'filed'},
      {'id': 'l', 'time_val': 'Long', 'when_val': 'Later', 'sort_state': 'filed'},
      {'id': 'b', 'time_val': 'Quick', 'when_val': 'Today', 'sort_state': 'blocked', 'blocked_by_project_id': 'x'},
    ];

    test('quick filter returns quick/medium and excludes blocked', () {
      final out = DoNextPicker.apply(tasks, filter: DoNextPicker.filterQuick);
      expect(out.map((e) => e['id']), ['q', 'm']);
    });

    test('low energy filter returns quick only', () {
      final out = DoNextPicker.apply(tasks, filter: DoNextPicker.filterLowEnergy);
      expect(out.map((e) => e['id']), ['q']);
    });

    test('waiting filter returns blocked items', () {
      final out = DoNextPicker.apply(tasks, filter: DoNextPicker.filterWaiting);
      expect(out.map((e) => e['id']), ['b']);
      expect(DoNextPicker.reason(out.first, filter: DoNextPicker.filterWaiting), contains('Waiting'));
    });

    test('default excludes blocked and gives one-line reason', () {
      final out = DoNextPicker.apply(tasks);
      expect(out.map((e) => e['id']), ['q', 'm', 'l']);
      expect(DoNextPicker.reason(out.first), contains('Why this?'));
    });
  });
}
