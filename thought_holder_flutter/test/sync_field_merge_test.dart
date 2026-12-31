import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/ble_merge_engine.dart';

/// Every column a user can change must survive a sync, whichever side changed it.
const _old = <String, Object?>{
  'bucket': null, 'bucket_id': null, 'sort_state': 'unsorted', 'where_val': 'unset',
  'project_id': null, 'blocked_by_project_id': null, 'subtasks_json': '[]',
  'is_pinned': 0, 'board_position': -1, 'pinned_at': null, 'recurrence': null,
  'reminder_at': null, 'due_at': null, 'action_text': null, 'measure_text': null,
  'deadline_at': null, 'trigger_text': null, 'sub_steps': null,
  'next_sub_step_index': 0, 'goal_target': null, 'goal_unit': null,
};
const _new = <String, Object?>{
  'bucket': 'Thesis', 'bucket_id': 'b1', 'sort_state': 'filed', 'where_val': 'laptop',
  'project_id': 'p1', 'blocked_by_project_id': 'p2', 'subtasks_json': '[{"id":"s"}]',
  'is_pinned': 1, 'board_position': 3, 'pinned_at': 50, 'recurrence': 'daily',
  'reminder_at': 60, 'due_at': 70, 'action_text': 'open it', 'measure_text': 'one page',
  'deadline_at': 80, 'trigger_text': 'after lunch', 'sub_steps': '["a"]',
  'next_sub_step_index': 1, 'goal_target': 5, 'goal_unit': 'pages',
};

Map<String, dynamic> _row(Map<String, Object?> fields, String stamp, String device) => {
      'id': 't', 'thought_id': 'LOG-0001', 'content': 'same text', 'created_at': 1,
      'done': 0, 'trashed': 0, 'status': 'active', 'revision': 2,
      'updated_at': '$stamp:0:$device', 'updated_by': device, ...fields,
    };

Map<String, dynamic> _bucket(String id, String kind, {int created = 1, int revision = 1, String stamp = '1000'}) => {
      'id': id, 'name': 'Thesis', 'kind': kind, 'status': 'active', 'created_at': created,
      'updated_at': '$stamp:0:d', 'updated_by': 'd', 'revision': revision,
    };

MergeResult _merge(Map<String, dynamic> local, Map<String, dynamic> remote,
        {List<Map<String, dynamic>>? localBuckets, List<Map<String, dynamic>>? remoteBuckets}) =>
    BleMergeEngine.mergeDatasets(
      localThoughts: [local],
      remoteThoughts: [remote],
      localBuckets: localBuckets ?? [_bucket('b1', 'project')],
      remoteBuckets: remoteBuckets ?? [_bucket('b1', 'project')],
      localTombstones: [],
      remoteTombstones: [],
      currentDeviceId: 'phone',
    );

void main() {
  test('a newer change on the other device arrives, field by field', () {
    final merged = _merge(_row(_old, '1000', 'phone'), _row(_new, '2000', 'laptop')).mergedThoughts.single;
    for (final e in _new.entries) {
      expect(merged[e.key], e.value, reason: e.key);
    }
  });

  test('a newer change on this device is kept, field by field', () {
    final merged = _merge(_row(_new, '2000', 'phone'), _row(_old, '1000', 'laptop')).mergedThoughts.single;
    for (final e in _new.entries) {
      expect(merged[e.key], e.value, reason: e.key);
    }
  });

  test('a newer "moved back to Inbox" is not undone by an older filing', () {
    final merged = _merge(_row(_new, '1000', 'phone'), _row(_old, '2000', 'laptop')).mergedThoughts.single;
    expect(merged['bucket'], isNull);
    expect(merged['bucket_id'], isNull);
  });

  test('a row that only has the bucket name stays filed', () {
    final named = _row({..._new, 'bucket_id': null}, '2000', 'laptop');
    final merged = _merge(_row(_old, '1000', 'phone'), named).mergedThoughts.single;
    expect(merged['bucket'], 'Thesis');
    expect(merged['bucket_id'], 'b1');
  });

  test('same-named buckets keep the kind the user chose', () {
    final result = _merge(
      _row(_old, '1000', 'phone'),
      _row(_old, '1000', 'laptop'),
      localBuckets: [_bucket('older', 'everyday', created: 1, stamp: '9000')],
      remoteBuckets: [_bucket('newer', 'idea', created: 2, revision: 2, stamp: '2000')],
    );
    final bucket = result.mergedBuckets.single;
    expect(bucket['id'], 'older');
    expect(bucket['kind'], 'idea');
  });

  group('ticks', () {
    Map<String, dynamic> ticked(int at, String stamp, String device) => _row(
        {'done': 1, 'status': 'completed', 'done_at': at, 'last_completed_at': at}, stamp, device);

    test('a later pin elsewhere does not undo a tick', () {
      final pinned = _row({'is_pinned': 1, 'board_position': 0, 'done_at': null}, '3000', 'laptop');
      for (final merged in [
        _merge(ticked(2000, '2000', 'phone'), pinned).mergedThoughts.single,
        _merge(pinned, ticked(2000, '2000', 'phone')).mergedThoughts.single,
      ]) {
        expect(merged['done'], 1);
        expect(merged['status'], 'completed');
        expect(merged['done_at'], 2000);
        expect(merged['last_completed_at'], 2000);
        expect(merged['is_pinned'], 1);
      }
    });

    test('a later untick wins, even if the ticked copy was changed afterwards', () {
      final unticked = _row({'done_at': -3000}, '3000', 'laptop');
      final merged = _merge(ticked(2000, '4000', 'phone'), unticked).mergedThoughts.single;
      expect(merged['done'], 0);
      expect(merged['status'], 'active');
      expect(merged['done_at'], -3000);
    });

    test('a repeat coming back late does not undo a newer tick', () {
      // The laptop reset yesterday's tick (1000) after the phone ticked today (2000).
      final reset = _row({'done_at': -1001, 'last_completed_at': 1000}, '3000', 'laptop');
      final merged = _merge(ticked(2000, '2000', 'phone'), reset).mergedThoughts.single;
      expect(merged['done'], 1);
      expect(merged['last_completed_at'], 2000);
    });

    test('a trashed task stays trashed', () {
      final trashed = _row({'trashed': 1, 'status': 'vaulted_trash', 'done_at': null}, '3000', 'laptop');
      final merged = _merge(ticked(2000, '2000', 'phone'), trashed).mergedThoughts.single;
      expect(merged['trashed'], 1);
      expect(merged['status'], 'vaulted_trash');
    });
  });
}
