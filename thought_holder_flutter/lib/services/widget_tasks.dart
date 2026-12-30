import 'dart:convert';

import '../widgets/task_info.dart';

/// What the home-screen widget is given, and what it hands back. Pure rules.

const widgetTaskLimit = 10;
const _textLimit = 300;

/// The tasks to show, best first, without any already ticked on the widget.
String widgetTasksJson(
  Iterable<Map<String, dynamic>> suggested,
  Iterable<Map<String, dynamic>> buckets, {
  Set<String> ticked = const {},
}) {
  final goals = {for (final b in buckets) '${b['name']}': b['kind'] == 'project'};
  return jsonEncode([
    for (final t in suggested.where((t) => !ticked.contains('${t['id']}')).take(widgetTaskLimit))
      {
        'id': '${t['id']}',
        'text': fullText(t).length > _textLimit ? '${fullText(t).substring(0, _textLimit)}…' : fullText(t),
        'goal': goals['${t['bucket']}'] == true ? '${t['bucket']}' : '',
      },
  ]);
}

/// The ids ticked on the widget. Anything unreadable counts as none.
List<String> tickedIds(String? raw) {
  try {
    final list = jsonDecode(raw ?? '[]');
    return list is List ? [for (final id in list) if (id is String) id] : const [];
  } on FormatException {
    return const [];
  }
}
