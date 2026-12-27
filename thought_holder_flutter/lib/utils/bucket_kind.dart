class BucketKinds {
  static const project = 'project';
  static const everyday = 'everyday';
  static const idea = 'idea';
  static const reference = 'reference';
  static const archive = 'archive';

  static const values = [project, everyday, idea, reference, archive];

  static String normalize(String? v) {
    final s = (v ?? '').trim().toLowerCase();
    return values.contains(s) ? s : everyday;
  }

  static String label(String? v) {
    switch (normalize(v)) {
      case project:
        return 'Projects';
      case everyday:
        return 'Everyday';
      case idea:
        return 'Ideas';
      case reference:
        return 'Reference';
      case archive:
        return 'Archive';
      default:
        return 'Everyday';
    }
  }

  static String singular(String? v) {
    switch (normalize(v)) {
      case project:
        return 'Project';
      case everyday:
        return 'Everyday';
      case idea:
        return 'Idea';
      case reference:
        return 'Reference';
      case archive:
        return 'Archive';
      default:
        return 'Everyday';
    }
  }

  /// Rule-based kind guess for an existing bucket name (used by Tidy prefill).
  static String guessForName(String name) {
    final n = name.trim().toLowerCase();
    if (n.isEmpty) return everyday;
    const projectHints = [
      'project', 'app', 'build', 'launch', 'thesis', 'final year', 'final-year',
      'client', 'startup', 'business', 'website', 'coursework', 'assignment'
    ];
    const referenceHints = ['reference', 'snippet', 'snippets', 'command', 'commands', 'quote', 'quotes', 'lookup', 'links', 'resources'];
    const ideaHints = ['idea', 'ideas', 'someday', 'maybe', 'inbox ideas'];
    const archiveHints = ['archive', 'done', 'old', 'finished'];
    bool has(List<String> hs) => hs.any((h) => n == h || n.contains(h));
    if (has(archiveHints)) return archive;
    if (has(referenceHints)) return reference;
    if (has(ideaHints)) return idea;
    if (has(projectHints)) return project;
    return everyday;
  }
}

class BucketProjectStatus {
  static const active = 'active';
  static const paused = 'paused';
  static const done = 'done';
  static const values = [active, paused, done];

  static String normalize(String? v) {
    final s = (v ?? '').trim().toLowerCase();
    return values.contains(s) ? s : active;
  }
}
