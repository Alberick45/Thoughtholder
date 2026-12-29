import '../library/thought_tags.dart';
import 'next_action.dart';

/// The person's own material for the changing line.
List<String> goalNames(Iterable<Map<String, dynamic>> buckets) => [
      for (final b in activeProjects(buckets))
        if (!(b['name'] ?? '').toString().startsWith('Unfiled ')) (b['name'] ?? '').toString(),
    ];

/// Short notes tagged Revisit: advice and affirmations they wrote themselves.
List<String> ownWords(Iterable<Map<String, dynamic>> thoughts) => [
      for (final t in thoughts)
        if ((t['trashed'] as num?)?.toInt() != 1 && tagsOf(t['tags']).contains('revisit'))
          if ((t['content'] ?? '').toString().trim() case final text when text.isNotEmpty && text.length <= 80) text,
    ];
