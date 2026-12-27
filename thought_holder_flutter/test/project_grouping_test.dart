import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/utils/project_grouping.dart';

void main() {
  group('ProjectGrouping', () {
    test('groups by project_id and keeps No project last', () {
      final items = [
        {'id': '1', 'project_id': 'B'},
        {'id': '2', 'project_id': null},
        {'id': '3', 'project_id': 'A'},
        {'id': '4', 'project_id': 'B'},
      ];
      final groups = ProjectGrouping.groupByProject(items);
      expect(groups.map((g) => g.key).toList(), ['A', 'B', '']);
      expect(groups[1].value.map((e) => e['id']).toList(), ['1', '4']);
      expect(ProjectGrouping.projectLabel(''), 'No project');
    });

    test('waitingOnLabel shows blocker title', () {
      final byId = {
        'p1': {'id': 'p1', 'title': 'Call landlord'},
      };
      final t = {'sort_state': 'blocked', 'blocked_by_project_id': 'p1'};
      expect(ProjectGrouping.waitingOnLabel(t, byId), 'Waiting on: Call landlord');
    });
  });
}
