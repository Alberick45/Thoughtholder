import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/utils/now_filter.dart';

void main() {
  test('filters by where and duration', () {
    final items = [
      {'id': '1', 'where_val': 'anywhere', 'time_val': 'Quick', 'sort_state': 'filed'},
      {'id': '2', 'where_val': 'out', 'time_val': 'Medium', 'sort_state': 'filed'},
      {'id': '3', 'where_val': 'laptop', 'time_val': 'Quick', 'sort_state': 'filed'},
      {'id': '4', 'where_val': 'anywhere', 'time_val': 'Quick', 'sort_state': 'blocked'},
    ];
    final out = NowFilter.apply(items, where: 'anywhere', maxMinutes: 5);
    expect(out.map((e) => e['id']), ['1']);
  });

  test('all where includes anywhere/out and excludes blocked', () {
    final items = [
      {'id': '1', 'where_val': 'anywhere', 'time_val': 'Quick', 'sort_state': 'filed'},
      {'id': '2', 'where_val': 'out', 'time_val': 'Long', 'sort_state': 'filed'},
      {'id': '3', 'where_val': 'out', 'time_val': 'Quick', 'blocked_by_project_id': 'x'},
    ];
    final out = NowFilter.apply(items, where: 'all', maxMinutes: 15);
    expect(out.map((e) => e['id']), ['1']);
  });
}
