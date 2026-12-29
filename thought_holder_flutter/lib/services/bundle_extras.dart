import '../library/thought_tags.dart';
import '../utils/bucket_kind.dart';
import '../utils/effort.dart';

/// The fields a `.thoughtbundle` carries beyond its original format. They are
/// optional: written only when set, so old and new files stay compatible.
/// Imported files are untrusted, so reading keeps only known names and types.
const List<String> _textColumns = [
  'where_val', 'project_id', 'blocked_by_project_id', 'subtasks_json', 'sort_state',
  'recurrence', 'action_text', 'measure_text', 'trigger_text', 'intent_type',
  'sub_steps', 'goal_unit',
];
const List<String> _numberColumns = [
  'board_position', 'pinned_at', 'reminder_at', 'due_at', 'deadline_at',
  'intent_confidence', 'next_sub_step_index', 'goal_target', 'done_at',
  'trashed_at', 'last_completed_at', 'edited_at', 'is_pinned',
];
const Map<String, Object> _defaults = {
  'where_val': 'unset',
  'subtasks_json': '[]',
  'intent_type': 'unknown',
  'intent_confidence': 0,
  'next_sub_step_index': 0,
  'is_pinned': 0,
  'board_position': -1,
};
const int _maxText = 100000;

String _ownTags(Object? raw) => Effort.withEnergy(withTags('', tagsOf(raw)), Effort.energyOf(raw));

Map<String, Object> extrasFromRow(Map<String, Object?> row) {
  final out = <String, Object>{};
  for (final column in [..._textColumns, ..._numberColumns]) {
    final value = row[column];
    if (value == null || value == '' || value == _defaults[column]) continue;
    // These two follow from the bucket, so only special states are kept.
    if (column == 'sort_state' && (value == 'filed' || value == 'unsorted')) continue;
    out[column] = value;
  }
  // Only the person's own choices: the app's markers can hold local file paths.
  final tags = _ownTags(row['tags']);
  if (tags.isNotEmpty) out['tags'] = tags;
  return out;
}

/// Database columns to set from an imported idea's `extra` section.
Map<String, Object> columnsFromExtras(Object? extra) {
  if (extra is! Map) return const {};
  final out = <String, Object>{};
  for (final column in _textColumns) {
    final value = extra[column];
    if (value is String && value.length <= _maxText) out[column] = value;
  }
  for (final column in _numberColumns) {
    final value = extra[column];
    if (value is num) out[column] = value;
  }
  final tags = _ownTags(extra['tags']);
  if (tags.isNotEmpty) out['tags'] = tags;
  return out;
}

Map<String, Object> bucketExtrasFromRow(Map<String, Object?> row) {
  final kind = BucketKinds.normalize(row['kind']?.toString());
  final status = BucketProjectStatus.normalize(row['status']?.toString());
  return {
    if (kind != BucketKinds.everyday) 'kind': kind,
    if (status != BucketProjectStatus.active) 'status': status,
  };
}
