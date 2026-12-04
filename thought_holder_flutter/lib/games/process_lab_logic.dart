import 'dart:convert';
import 'package:http/http.dart' as http;

// Process Lab: describe how to do something, see it as a flow, keep tweaking it.
// This file is pure logic (plus one network call) so it can be tested.

/// One step in a process.
class ProcessStep {
  final String emoji;
  final String label;
  final String detail; // the chosen style, like "diagonally"
  final List<String> choices; // ways to do this step; tap one to pick
  const ProcessStep(this.label, {this.emoji = '', this.detail = '', this.choices = const []});

  ProcessStep withDetail(String d) => ProcessStep(label, emoji: emoji, detail: d, choices: choices);
  ProcessStep withLabel(String l) => ProcessStep(l, emoji: emoji, detail: detail, choices: choices);

  Map<String, dynamic> toJson() => {'emoji': emoji, 'label': label, 'detail': detail};

  static ProcessStep? fromJson(Object? j) {
    if (j is String && j.trim().isNotEmpty) return ProcessStep(j.trim(), emoji: emojiFor(j));
    if (j is! Map) return null;
    final label = (j['label'] ?? j['step'] ?? j['name'] ?? '').toString().trim();
    if (label.isEmpty) return null;
    final e = (j['emoji'] ?? '').toString().trim();
    return ProcessStep(label,
        emoji: e.isNotEmpty && e.runes.length <= 4 ? e : emojiFor(label),
        detail: (j['detail'] ?? j['description'] ?? '').toString().trim(),
        choices: j['choices'] is List ? [for (final c in j['choices'] as List) c.toString()] : const []);
  }
}

/// Questions to design, easiest first. Level N shows entry N-1.
const processPrompts = <String>[
  'Make a sandwich',
  'Brew a cup of tea',
  'Brush your teeth',
  'Wash a load of clothes',
  'Cook a pot of rice',
  'Get ready for school or work in the morning',
  'Plant a seed and grow it',
  'Plan a birthday party',
  'Pack for a weekend trip',
  'Change a flat tyre',
  'Prepare for a job interview',
  'Write and send a report',
  'Move to a new home',
  'Launch a small online shop',
  'Organise a school fundraiser',
  'Learn a new language in 90 days',
  'Run a first 5 km race',
  'Plan a wedding',
  'Build a simple website',
  'Start a small business',
];

String processPromptFor(int level) => processPrompts[(level - 1) % processPrompts.length];

const _emojiWords = <String, String>{
  'bread': '🍞', 'cheese': '🧀', 'cut': '🔪', 'slice': '🔪', 'chop': '🔪', 'knife': '🔪',
  'water': '💧', 'boil': '♨️', 'kettle': '♨️', 'tea': '🍵', 'coffee': '☕', 'cup': '🥤',
  'wash': '🧼', 'soap': '🧼', 'clean': '🧽', 'dry': '🌬️', 'fold': '👕', 'clothes': '👕',
  'cook': '🍳', 'fry': '🍳', 'rice': '🍚', 'salt': '🧂', 'butter': '🧈', 'egg': '🥚',
  'tomato': '🍅', 'lettuce': '🥬', 'meat': '🥩', 'ham': '🥩', 'serve': '🍽️', 'eat': '😋',
  'plan': '📝', 'list': '📝', 'write': '✍️', 'email': '📧', 'send': '📤', 'call': '📞',
  'buy': '🛒', 'shop': '🛒', 'pay': '💳', 'money': '💰', 'budget': '💰',
  'pack': '🎒', 'bag': '🎒', 'travel': '✈️', 'drive': '🚗', 'tyre': '🛞', 'tire': '🛞',
  'plant': '🌱', 'seed': '🌱', 'grow': '🌿', 'sun': '☀️',
  'brush': '🪥', 'teeth': '🪥', 'sleep': '😴', 'wake': '⏰', 'alarm': '⏰', 'time': '⏱️',
  'invite': '💌', 'party': '🎉', 'cake': '🎂', 'decorate': '🎈', 'music': '🎵',
  'learn': '📚', 'study': '📚', 'read': '📖', 'test': '✅', 'check': '✅', 'review': '🔍',
  'build': '🔧', 'fix': '🔧', 'code': '💻', 'website': '🌐', 'design': '🎨', 'launch': '🚀',
  'run': '🏃', 'walk': '🚶', 'stretch': '🧘', 'start': '🏁', 'finish': '🏁', 'end': '🏁',
  'open': '📂', 'close': '🔒', 'clean up': '🧹', 'tidy': '🧹',
};

String emojiFor(String label) {
  final l = label.toLowerCase();
  for (final e in _emojiWords.entries) {
    if (l.contains(e.key)) return e.value;
  }
  return '🔹';
}

// ------------------------------------------------------------------ parsing

/// Pulls a list of steps out of whatever the model returned (clean JSON,
/// JSON wrapped in text, or a plain numbered list).
List<ProcessStep> parseSteps(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return [];
  for (final candidate in _jsonCandidates(text)) {
    try {
      var d = jsonDecode(candidate);
      if (d is Map) d = d['steps'] ?? d['process'] ?? d['flow'] ?? d.values.firstWhere((v) => v is List, orElse: () => null);
      if (d is List) {
        final out = [for (final j in d) ?ProcessStep.fromJson(j)];
        if (out.isNotEmpty) return out;
      }
    } catch (_) {}
  }
  return localSteps(text);
}

Iterable<String> _jsonCandidates(String t) sync* {
  yield t;
  final o = t.indexOf('{'), c = t.lastIndexOf('}');
  if (o >= 0 && c > o) yield t.substring(o, c + 1);
  final ao = t.indexOf('['), ac = t.lastIndexOf(']');
  if (ao >= 0 && ac > ao) yield t.substring(ao, ac + 1);
}

final _lead = RegExp(r'^\s*(?:\d+[\).:-]?|[-*•])\s*|^\s*(?:first(?:ly)?|next|then|after that|finally|lastly|and)[,:]?\s+', caseSensitive: false);

/// Works offline: splits a description into steps.
List<ProcessStep> localSteps(String text) {
  var parts = text
      .split(RegExp(r'\n+|;|,|(?<=[a-z0-9\)])\.\s+|\bthen\b|\bafter that\b|\band then\b', caseSensitive: false))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  if (parts.length <= 1) {
    parts = text.split(RegExp(r',|\bnext\b', caseSensitive: false)).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
  }
  final out = <ProcessStep>[];
  for (var p in parts) {
    for (var i = 0; i < 3; i++) {
      p = p.replaceFirst(_lead, '').trim();
    }
    p = p.replaceAll(RegExp(r'[.!]+$'), '').trim();
    if (p.isEmpty) continue;
    final label = p[0].toUpperCase() + p.substring(1);
    out.add(ProcessStep(label, emoji: emojiFor(label)));
    if (out.length >= 16) break;
  }
  return out;
}

// ---------------------------------------------------------- offline editing

String _norm(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

Set<String> _keywords(String s) =>
    _norm(s).split(' ').where((w) => w.length > 2 && !const {'the', 'and', 'all', 'step', 'steps', 'part'}.contains(w)).map(_stem).toSet();

String _stem(String w) => w.length > 4 && w.endsWith('s') ? w.substring(0, w.length - 1) : w;

bool _matches(ProcessStep s, Set<String> words) {
  if (words.isEmpty) return false;
  final have = _keywords(s.label)..addAll(_keywords(s.detail));
  return words.any(have.contains);
}

/// Applies a plain-English change without internet: remove, add (before or
/// after something), move, or just add a step. Returns the new steps and a
/// one-line note about what happened.
({List<ProcessStep> steps, String note}) localEdit(List<ProcessStep> steps, String instruction) {
  var cur = [...steps];
  final notes = <String>[];
  final clauses = instruction
      .split(RegExp(r'\n+|;|,|\band then\b|\bthen\b|\band\b(?=\s+(?:remove|delete|add|move|skip|drop|put)\b)', caseSensitive: false))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty);
  for (final c in clauses) {
    final l = c.toLowerCase();
    final rm = RegExp(r'^(?:please\s+)?(?:remove|delete|skip|drop|get rid of|take out|without)\s+(?:the\s+)?(.+)$').firstMatch(l);
    final mv = RegExp(r'^move\s+(?:the\s+)?(.+?)\s+to\s+(?:the\s+)?(start|beginning|first|end|last)$').firstMatch(l);
    final add = RegExp(r'^(?:add|include|put in|insert)\s+(.+?)(?:\s+(after|before)\s+(?:the\s+)?(.+))?$').firstMatch(l);
    if (rm != null) {
      final words = _keywords(rm.group(1)!);
      final before = cur.length;
      cur = cur.where((s) => !_matches(s, words)).toList();
      notes.add(before == cur.length ? 'Nothing matched "${rm.group(1)}"' : 'Removed ${before - cur.length}');
    } else if (mv != null) {
      final words = _keywords(mv.group(1)!);
      final i = cur.indexWhere((s) => _matches(s, words));
      if (i < 0) {
        notes.add('Could not find "${mv.group(1)}"');
      } else {
        final s = cur.removeAt(i);
        final toStart = {'start', 'beginning', 'first'}.contains(mv.group(2));
        toStart ? cur.insert(0, s) : cur.add(s);
        notes.add('Moved "${s.label}"');
      }
    } else {
      var text = c;
      String? where, anchor;
      if (add != null) {
        text = c.substring(c.toLowerCase().indexOf(add.group(1)!), c.toLowerCase().indexOf(add.group(1)!) + add.group(1)!.length);
        where = add.group(2);
        anchor = add.group(3);
      }
      final label = text.isEmpty ? c : text[0].toUpperCase() + text.substring(1);
      final step = ProcessStep(label, emoji: emojiFor(label));
      var at = cur.length;
      if (where != null && anchor != null) {
        final i = cur.indexWhere((s) => _matches(s, _keywords(anchor!)));
        if (i >= 0) at = where == 'after' ? i + 1 : i;
      }
      cur.insert(at, step);
      notes.add('Added "${step.label}"');
    }
  }
  return (steps: cur, note: notes.isEmpty ? 'No change' : notes.join(' · '));
}

// ------------------------------------------------------------------- the AI

const _system = 'You turn a described process into a clean ordered list of steps for a visual flowchart. '
    'Reply with ONLY JSON: {"steps":[{"emoji":"one emoji","label":"short action, max 6 words","detail":"optional few words"}]}. '
    'Use between 3 and 14 steps. Follow the user\'s wording and choices exactly. '
    'When given the current steps and a change request, return the FULL updated list with the change applied: '
    'remove what they say to remove, add what they say to add, reorder if asked, and keep everything else as it was.';

/// Asks Groq to build or change a process. Returns null on any failure so the
/// caller can fall back to the offline version.
Future<List<ProcessStep>?> askProcessAi({
  required String apiKey,
  required String title,
  required String description,
  List<ProcessStep> current = const [],
  http.Client? client,
}) async {
  if (apiKey.trim().isEmpty) return null;
  final c = client ?? http.Client();
  final user = current.isEmpty
      ? 'Process: $title\nMy description:\n$description'
      : 'Process: $title\nCurrent steps:\n${jsonEncode([for (final s in current) s.toJson()])}\nChange request:\n$description';
  for (final model in const ['llama-3.3-70b-versatile', 'llama-3.1-8b-instant']) {
    try {
      final r = await c
          .post(
            Uri.parse('https://api.groq.com/openai/v1/chat/completions'),
            headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer ${apiKey.trim()}'},
            body: jsonEncode({
              'model': model,
              'messages': [
                {'role': 'system', 'content': _system},
                {'role': 'user', 'content': user},
              ],
              'temperature': 0.3,
              'max_tokens': 900,
              'response_format': {'type': 'json_object'},
            }),
          )
          .timeout(const Duration(seconds: 25));
      if (r.statusCode != 200) continue;
      final content = jsonDecode(r.body)['choices']?[0]?['message']?['content']?.toString() ?? '';
      final steps = parseSteps(content);
      if (steps.isNotEmpty) return steps;
    } catch (_) {
      continue;
    }
  }
  return null;
}

// --------------------------------------------------------------- block trays

const _sandwichKit = <ProcessStep>[
  ProcessStep('Get two slices of bread', emoji: '🍞'),
  ProcessStep('Toast the bread', emoji: '♨️', choices: ['Lightly', 'Golden', 'Dark']),
  ProcessStep('Spread something', emoji: '🧈', choices: ['Butter', 'Mayo', 'Jam', 'Peanut butter']),
  ProcessStep('Add cheese', emoji: '🧀'),
  ProcessStep('Add tomato', emoji: '🍅'),
  ProcessStep('Add lettuce', emoji: '🥬'),
  ProcessStep('Add ham', emoji: '🥩'),
  ProcessStep('Close the sandwich', emoji: '🥪'),
  ProcessStep('Cut it', emoji: '🔪', choices: ['In half', 'Diagonally', 'In quarters', 'Into fingers']),
  ProcessStep('Put it on a plate', emoji: '🍽️'),
  ProcessStep('Wash your hands', emoji: '🧼'),
  ProcessStep('Eat it', emoji: '😋'),
];

const _teaKit = <ProcessStep>[
  ProcessStep('Fill the kettle', emoji: '💧'),
  ProcessStep('Boil the water', emoji: '♨️'),
  ProcessStep('Put a tea bag in a cup', emoji: '🍵'),
  ProcessStep('Pour the water', emoji: '🫖'),
  ProcessStep('Let it steep', emoji: '⏱️', choices: ['2 minutes', '3 minutes', '5 minutes']),
  ProcessStep('Add something', emoji: '🥛', choices: ['Milk', 'Sugar', 'Lemon', 'Honey']),
  ProcessStep('Remove the tea bag', emoji: '🗑️'),
  ProcessStep('Stir', emoji: '🥄'),
  ProcessStep('Enjoy it', emoji: '😌'),
];

const _genericKit = <ProcessStep>[
  ProcessStep('Decide the goal', emoji: '🎯'),
  ProcessStep('Make a list of what is needed', emoji: '📝'),
  ProcessStep('Gather everything', emoji: '🧰'),
  ProcessStep('Set a time', emoji: '⏰', choices: ['Today', 'This week', 'This month']),
  ProcessStep('Ask someone for help', emoji: '🤝'),
  ProcessStep('Do the main part', emoji: '🔧'),
  ProcessStep('Check the result', emoji: '✅'),
  ProcessStep('Fix what is wrong', emoji: '🛠️'),
  ProcessStep('Clean up', emoji: '🧹'),
  ProcessStep('Celebrate', emoji: '🎉'),
];

/// The blocks on the tray for a challenge. Tap or drag them into the flow.
List<ProcessStep> kitFor(String title) {
  final t = title.toLowerCase();
  if (t.contains('sandwich')) return _sandwichKit;
  if (t.contains('tea')) return _teaKit;
  return _genericKit;
}

/// Asks the AI for extra blocks that fit the challenge (needs a Groq key).
Future<List<ProcessStep>?> askKitAi({required String apiKey, required String title}) => askProcessAi(
      apiKey: apiKey,
      title: title,
      description: 'Give me 12 useful building-block steps for this process, in a mixed-up order, including a couple of optional or tempting wrong turns. For steps with options, add a "choices" array of 2 to 4 short options.',
    );
