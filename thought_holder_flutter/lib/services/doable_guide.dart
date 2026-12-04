// Plain-language help for "Make it doable". Pure functions, no screens, so the
// wording rules can be tested and reused anywhere that asks people to describe
// a task, a goal or "how will I know it's done".

/// The five ways most people can tell something is finished.
enum MeasureKind { finish, count, percent, state, time }

const measureKindLabels = <MeasureKind, String>{
  MeasureKind.finish: 'I just finish it',
  MeasureKind.count: 'A number',
  MeasureKind.percent: 'A percentage',
  MeasureKind.state: 'Something becomes true',
  MeasureKind.time: 'Time I spend',
};

const measureKindHelp = <MeasureKind, String>{
  MeasureKind.finish: 'Done or not done. Best for small, clear jobs like "send the email".',
  MeasureKind.count: 'Count something. For example 50 emails deleted, 3 pages written, 10 calls made.',
  MeasureKind.percent: 'Say how much of it counts as a win. For example "finish 30% today".',
  MeasureKind.state: 'Describe how things look when you are done. For example "my inbox has free space".',
  MeasureKind.time: 'Do not chase a result. Just show up for a set time, like 25 minutes.',
};

/// The sentence saved as the "measure". Never empty for a kind that has enough
/// information; returns '' when something needed is missing.
String composeMeasure(
  MeasureKind kind, {
  int? count,
  String unit = '',
  int percent = 100,
  String state = '',
  int minutes = 25,
}) {
  switch (kind) {
    case MeasureKind.finish:
      return 'Done when it is finished.';
    case MeasureKind.count:
      if (count == null || count <= 0) return '';
      final u = unit.trim();
      return 'Done when I reach $count${u.isEmpty ? '' : ' $u'}.';
    case MeasureKind.percent:
      final p = percent.clamp(1, 100);
      return p >= 100 ? 'Done when all of it is finished.' : 'Done when I finish $p% of it.';
    case MeasureKind.state:
      final s = state.trim();
      if (s.isEmpty) return '';
      final cleaned = s.replaceAll(RegExp(r'[.!]+$'), '');
      return 'Done when $cleaned.';
    case MeasureKind.time:
      final m = minutes <= 0 ? 25 : minutes;
      return 'Done after I spend $m minutes on it.';
  }
}

/// Fills the number boxes for [kind] from an old saved measure, so reopening
/// the sheet shows what the person chose before. Returns null if unknown.
MeasureKind? kindOfMeasure(String measure) {
  final m = measure.toLowerCase();
  if (m.trim().isEmpty) return null;
  if (m.contains('% of it') || m.contains('all of it is finished')) return MeasureKind.percent;
  if (RegExp(r'spend \d+ minutes').hasMatch(m)) return MeasureKind.time;
  if (RegExp(r'done when i reach \d+').hasMatch(m)) return MeasureKind.count;
  if (m.contains('is finished')) return MeasureKind.finish;
  return MeasureKind.state;
}

/// Ready-made examples a person can tap, matched to what they are doing.
List<String> measureExamples(String intent, String action) {
  final a = action.toLowerCase();
  if (a.contains('email') || a.contains('gmail') || a.contains('inbox')) {
    return const [
      'Delete 50 old emails',
      'My inbox has free space',
      'Reply to every email from this week',
    ];
  }
  if (a.contains('write') || a.contains('essay') || a.contains('report') || a.contains('draft')) {
    return const ['Write 300 words', 'Finish the first page', 'Spend 25 minutes writing'];
  }
  if (a.contains('clean') || a.contains('tidy') || a.contains('organi')) {
    return const ['The desk is clear', 'Finish one room', 'Spend 15 minutes tidying'];
  }
  if (a.contains('learn') || a.contains('study') || a.contains('read')) {
    return const ['Finish one chapter', 'Study for 30 minutes', 'Answer 10 practice questions'];
  }
  if (intent == 'habit') return const ['Do it 5 days this week', 'Spend 10 minutes on it', 'Tick it off each day'];
  if (intent == 'goal') return const ['Reach 10 of them', 'Finish 30% this week', 'It works the way I want'];
  return const ['Finish it today', 'Finish 30% of it', 'It is sent and confirmed'];
}

const _commonVerbs = {
  'call', 'write', 'send', 'buy', 'book', 'pay', 'clean', 'fix', 'make', 'finish', 'start', 'delete', 'read',
  'study', 'learn', 'plan', 'email', 'text', 'open', 'create', 'draw', 'cook', 'wash', 'organise', 'organize',
  'check', 'update', 'submit', 'print', 'sort', 'pack', 'practice', 'practise', 'review', 'schedule', 'set',
  'find', 'ask', 'visit', 'order', 'sign', 'register', 'apply', 'build', 'install', 'download', 'upload',
  'reply', 'walk', 'run', 'tidy', 'watch', 'record', 'prepare', 'list', 'choose', 'decide', 'talk', 'go',
};

/// A gentle nudge about the "first thing I will do" box, or null when it is fine.
/// Never blocks; it only helps people who are unsure how to write it.
String? actionHint(String action) {
  final t = action.trim();
  if (t.isEmpty) {
    return 'Write the first small thing you will actually do. Example: "Open Gmail and delete 50 old emails".';
  }
  final words = t.split(RegExp(r'\s+'));
  if (words.length < 3) {
    return 'Add a few more words so future-you knows exactly what to do. Example: "Call the dentist and book a time".';
  }
  if (!_commonVerbs.contains(words.first.toLowerCase().replaceAll(RegExp(r'[^a-z]'), ''))) {
    return 'Tip: starting with an action word (call, write, delete, book...) makes it easier to begin.';
  }
  return null;
}

/// "How long will it take" in words people understand.
const effortHelp = <String, String>{
  'Quick': 'Under 15 minutes',
  'Medium': 'Up to an hour',
  'Long': 'More than an hour',
};

/// What each kind of thing means, in one line.
const intentHelp = <String, String>{
  'task': 'One thing you do once. When it is done, it is finished.',
  'habit': 'Something you repeat, like every morning or three times a week.',
  'goal': 'Something you grow toward, usually with a number to reach.',
  'reminder': 'Something you must not forget at a certain time.',
  'idea': 'Just a thought for now. No action needed yet.',
};

/// Quick answers for "what will remind you to do it?".
const cueSuggestions = <String>[
  'After I wake up',
  'After breakfast',
  'When I get to work',
  'After lunch',
  'When I get home',
  'Before bed',
];

/// "Today / Soon / Later" worked out from a due date, so people never pick it.
String whenLabelFor(DateTime? due, DateTime now) {
  if (due == null) return 'Soon';
  final d = DateTime(due.year, due.month, due.day).difference(DateTime(now.year, now.month, now.day)).inDays;
  return d <= 0 ? 'Today' : (d <= 7 ? 'Soon' : 'Later');
}
