/// Optional labels that sit beside the five kinds. An idea can have several.
///
/// They are kept in the existing `tags` text field as `#name` entries, next to
/// the app's own markers (such as `text-entry`), which are left as they are.
const Map<String, String> userTags = {
  'personal': 'Personal',
  'work': 'Work',
  'school': 'School',
  'revisit': 'Revisit',
};

Set<String> tagsOf(Object? raw) {
  final parts = (raw ?? '').toString().split(',').toSet();
  return {for (final k in userTags.keys) if (parts.contains('#$k')) k};
}

String withTags(Object? raw, Set<String> tags) => [
      for (final p in (raw ?? '').toString().split(','))
        if (p.isNotEmpty && !(p.startsWith('#') && userTags.containsKey(p.substring(1)))) p,
      for (final k in userTags.keys)
        if (tags.contains(k)) '#$k',
    ].join(',');
