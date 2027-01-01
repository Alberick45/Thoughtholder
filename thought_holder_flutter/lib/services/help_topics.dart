/// Plain-language help: where am I, what can I do here, and how do I find X.
///
/// Pure data and pure functions (no Flutter) so it is easy to test and extend.
/// To add help for a new feature: add a [HelpTopic] to [helpTopics] and, if the
/// feature has its own screen, map it in [helpContextFor]. Nothing else changes.
library;

/// Where a "Take me there" button can send the person.
enum HelpGo { today, goals, capture, library, sorted, unsorted, trash, games, none }

class HelpTopic {
  final String id;
  final String title;

  /// One sentence: what this is, in everyday words.
  final String summary;

  /// What the person can do, as short actions.
  final List<String> actions;

  /// Words people might type when looking for this (search matches these too).
  final List<String> keywords;
  final HelpGo go;

  const HelpTopic({
    required this.id,
    required this.title,
    required this.summary,
    this.actions = const [],
    this.keywords = const [],
    this.go = HelpGo.none,
  });
}

const List<HelpTopic> helpTopics = [
  HelpTopic(
    id: 'today',
    title: 'Today',
    summary: 'Your home. It shows the one thing to do next, so you do not have to decide.',
    actions: [
      'Today shows only what you chose for today. Goal steps and put-off tasks wait on the Board. It starts clear each day: anything left over is asked about, and Later keeps it on your list. "Not today" under a task takes it off today. Plan my day lets you choose from what you have, or type it.',
      'Finish a step and Today asks what comes next for that goal. Tap a task for "Too big? Break it down". On a computer, minimising the window or pressing Ctrl+Shift+N leaves a small "What\'s next?" window. Set where you are heading in Settings > My direction; Wi-Fi sync copies it to your other device. A weekly check-in asks if you are still moving.',
      'Tap Start focus to work on one task at a time.',
      'Tap a task to open it.',
      'Lost anywhere else? Come back here.',
    ],
    keywords: ['home', 'start', 'next', 'what do i do', 'focus', 'main task', 'lost'],
    go: HelpGo.today,
  ),
  HelpTopic(
    id: 'goals',
    title: 'My goals and check-in',
    summary: 'Up to three goals. Today shows one step for each and only offers what helps them.',
    actions: [
      'See them on Today under "My goals", or in Settings > My goals and check-in.',
      'Pick or change them with "Choose my goals".',
      'Say which project helps which goal. Choose "No goal" for ones that do not.',
      'Tap "Find ideas for my goals" to link single ideas.',
    ],
    keywords: ['goal', 'goals', 'check-in', 'checkin', 'check in', 'weekly', 'direction', 'project'],
    go: HelpGo.goals,
  ),
  HelpTopic(
    id: 'capture',
    title: 'Capture an idea',
    summary: 'Get a thought out of your head fast. Talk or type. You do not need to organise it now.',
    actions: [
      'Tap the mic and speak, or type in the box.',
      'It lands in the Inbox. Sort it later.',
      'Ctrl+Shift+B opens Capture from anywhere on Windows.',
    ],
    keywords: ['add', 'new', 'record', 'voice', 'mic', 'type', 'write', 'idea', 'thought', 'note'],
    go: HelpGo.capture,
  ),
  HelpTopic(
    id: 'library',
    title: 'Library',
    summary: 'Everything you saved, in three places: Board, Inbox and Browse.',
    actions: [
      'Board: your pinned ideas as sticky notes.',
      'Inbox: new ideas waiting to be sorted.',
      'Browse: everything you sorted, in one list.',
      'The ⋮ menu has Trash and "Re-sort old buckets".',
    ],
    keywords: ['board', 'saved', 'all', 'find', 'ideas', 'browse', 'buckets', 'folders'],
    go: HelpGo.library,
  ),
  HelpTopic(
    id: 'unsorted',
    title: 'Inbox',
    summary: 'New ideas, one at a time, so it never feels like a pile.',
    actions: [
      'Tap Project, Everyday, Idea, Reference or Archive to move it to Browse. That one tap is all you need. The highlighted one is a suggestion.',
      'Project has a finish line. Everyday is ongoing life. Idea is for someday. Reference is to look up. Archive is put away, not deleted.',
      'Tap "+ Add details" under the note for Tags, Where, How long and Energy. All optional, saved as you tap. Tap a chosen one again to unset it.',
      'Tags are Personal, Work, School, or Revisit for advice you want to read again.',
      'Today\'s 5-20m and Low energy filters show only what you have marked.',
      'A to-do goes in Everyday, or in Project if it is part of one.',
      'Skip keeps it for later. Previous goes back, even after you moved one to Browse.',
      'Keys on a computer: 1 to 5 sort, S skips, P or Left goes back.',
    ],
    keywords: ['sort', 'unsorted', 'skip', 'previous', 'back', 'undo', 'file', 'inbox', 'kinds', 'project', 'everyday', 'reference', 'archive'],
    go: HelpGo.unsorted,
  ),
  HelpTopic(
    id: 'sorted',
    title: 'Browse and old buckets',
    summary: 'Every idea you sorted, in one list you can search and filter.',
    actions: [
      'Choose a kind along the top. Filters has Where, Tags, and To do or Finished; tap a chip under the kinds to remove that filter. Archive shows what you put away.',
      'Tick the box, then choose Done (green) or Trash (red). Untick it under Finished to bring it back. Tap the idea to change its details, or use ⋮ then Open for the full page.',
      'Use ⋮ on an idea to move it, send it back to the Inbox or trash it.',
      'Old buckets: in the Library ⋮ menu choose "Re-sort old buckets". Give a whole bucket a kind, or sort its ideas one by one.',
    ],
    keywords: ['bucket', 'folder', 'move', 'category', 'group', 'sorted', 'filed', 'filter', 'search', 'find', 'done', 'resort', 're-sort', 'browse'],
    go: HelpGo.sorted,
  ),
  HelpTopic(
    id: 'doable',
    title: 'Make it doable',
    summary: 'Turns a fuzzy idea into a task you can start: first action, how you will know it is done, when, how long.',
    actions: [
      'Open it from the menu on a Board card or an old bucket card.',
      'Every question can be skipped.',
      'You can also file the idea to a bucket from there.',
    ],
    keywords: ['task', 'goal', 'measure', 'deadline', 'time', 'when', 'due', 'plan', 'steps', 'break down', 'action'],
  ),
  HelpTopic(
    id: 'focus',
    title: 'Focus',
    summary: 'One task, one small step at a time. Nothing else on screen.',
    actions: [
      'Step done moves to the next small step.',
      'Break it down splits a big task into tiny steps.',
      'Stuck? Tap "I am stuck" and answer one question.',
      'Not now moves it away with no penalty.',
      'The small music note (top right) opens your own songs and playlists, no internet needed.',
    ],
    keywords: ['stuck', 'focus', 'timer', 'adhd', 'overwhelmed', 'cannot start', 'procrastinate', 'step', 'music', 'song', 'playlist'],
  ),
  HelpTopic(
    id: 'pinned',
    title: 'Needs attention (the Board)',
    summary: 'The Board holds up to 7 things you could not do today but should not lose. Later on Today puts a task there. A pinned idea shows greyed out elsewhere with a red PINNED stamp.',
    actions: ['Right-click or press and hold a note, then Do it today.', 'Use the ⋯ menu on the idea to unpin it.'],
    keywords: ['pin', 'pinned', 'board', 'sticky', 'grey', 'stamp', 'attention', 'later'],
  ),
  HelpTopic(
    id: 'trash',
    title: 'Trash and undo',
    summary: 'Deleted ideas wait in Trash. Nothing is lost until you empty it.',
    actions: [
      'Right after trashing, tap Undo in the message that appears.',
      'To restore later: Library, then the ⋮ menu, then Trash.',
    ],
    keywords: ['delete', 'trash', 'remove', 'restore', 'undo', 'recover', 'deleted', 'lost idea'],
    go: HelpGo.trash,
  ),
  HelpTopic(
    id: 'games',
    title: 'Brain games',
    summary: 'Short games for your brain. They share hearts and coins. Sorting ideas earns hearts.',
    actions: [
      'A heart lets you play a game. You get 5 a day.',
      'Out of hearts? Sort 5 ideas to earn one, or spend 20 coins.',
      'Quick wins is free and uses your real tasks.',
    ],
    keywords: ['game', 'hearts', 'coins', 'play', 'level', 'process lab', 'sprint', 'quiz', 'out of hearts'],
    go: HelpGo.none,
  ),
  HelpTopic(
    id: 'process_lab',
    title: 'Process Lab',
    summary: 'Design a process (like making a sandwich) by dragging blocks. Tap a step to change it.',
    actions: [
      'Drag a block from the tray into the list.',
      'Tap a step to pick a choice, rename or remove it.',
      'Previous and Next move between challenges. Your work is kept.',
    ],
    keywords: ['process', 'lab', 'sandwich', 'drag', 'blocks', 'steps game'],
    go: HelpGo.none,
  ),
  HelpTopic(
    id: 'settings',
    title: 'Settings and AI',
    summary: 'The gear at the top. Connect Groq for AI help, change theme, sounds, reminders and tray behaviour.',
    actions: [
      'AI features work without a key using simple built-in rules.',
      'Close to tray: the X hides the app; Exit in the tray menu quits it.',
    ],
    keywords: ['settings', 'groq', 'ai', 'key', 'theme', 'dark', 'sound', 'notifications', 'tray', 'startup', 'reminder', 'close'],
  ),
  HelpTopic(
    id: 'backup',
    title: 'Backup and sync',
    summary: 'Keep your ideas safe and move them between your phone and computer.',
    actions: ['Find backup and sync in Settings.'],
    keywords: ['backup', 'sync', 'wifi', 'bluetooth', 'phone', 'restore', 'export', 'drive', 'transfer'],
  ),
];

/// Turns the app's navigation state into the id of the topic to show first.
String helpContextFor({
  required int tab,
  required String subTab,
  required bool trashOpen,
  required bool bucketOpen,
}) {
  switch (tab) {
    case 0:
      return 'today';
    case 1:
      return 'capture';
    case 2:
      if (trashOpen) return 'trash';
      if (bucketOpen) return 'sorted';
      if (subTab == 'unsorted') return 'unsorted';
      if (subTab == 'sorted' || subTab == 'done') return 'sorted';
      return 'library';
    case 3:
      return 'games';
    default:
      return 'today';
  }
}

HelpTopic helpTopicById(String id) =>
    helpTopics.firstWhere((t) => t.id == id, orElse: () => helpTopics.first);

/// Finds topics for what the person typed. Every word must match somewhere
/// (title, summary, keywords or actions); title and keyword hits rank higher.
/// An empty query returns nothing so the caller can show the default view.
List<HelpTopic> searchHelp(String query, {List<HelpTopic> topics = helpTopics}) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.length > 1).toList();
  if (words.isEmpty) return const [];
  final scored = <MapEntry<HelpTopic, int>>[];
  for (final t in topics) {
    final title = t.title.toLowerCase();
    final keys = t.keywords.join(' ').toLowerCase();
    final body = '${t.summary} ${t.actions.join(' ')}'.toLowerCase();
    var score = 0;
    var all = true;
    for (final w in words) {
      var hit = 0;
      if (title.contains(w)) hit += 5;
      if (keys.contains(w)) hit += 4;
      if (body.contains(w)) hit += 1;
      if (hit == 0) {
        all = false;
        break;
      }
      score += hit;
    }
    if (all) scored.add(MapEntry(t, score));
  }
  scored.sort((a, b) => b.value.compareTo(a.value));
  return scored.map((e) => e.key).toList();
}

/// "What is making this hard?" for the Focus screen. Each reason maps to the
/// one thing that usually helps, so a person who is stuck gets a next move.
enum StuckReason { dontKnowStart, tooBig, notInMood, missingSomething, distracted }

class StuckAdvice {
  final StuckReason reason;
  final String label;
  final String advice;

  /// What the app can do for them: 'break', 'timer', 'later', 'addStep'.
  final String action;
  const StuckAdvice(this.reason, this.label, this.advice, this.action);
}

const List<StuckAdvice> stuckOptions = [
  StuckAdvice(StuckReason.dontKnowStart, 'I do not know where to start',
      'Answer this: what is the very first thing you would touch or open? Make that the first step.', 'break'),
  StuckAdvice(StuckReason.tooBig, 'It feels too big',
      'Split it until the first step takes under two minutes.', 'break'),
  StuckAdvice(StuckReason.notInMood, 'I am not in the mood',
      'Agree to just 5 minutes. You can stop after. Starting is the hard part.', 'timer'),
  StuckAdvice(StuckReason.missingSomething, 'I am missing something',
      'Add a step for getting it (a person, a file, a login), then do that first.', 'addStep'),
  StuckAdvice(StuckReason.distracted, 'I keep getting distracted',
      'Set a short timer and put your phone out of reach. Or move this to later.', 'timer'),
];

/// Guiding questions for each slot when breaking a task down.
/// Index 0 is the first step, the last slot is the finish line.
String stepQuestion(int index, int total) {
  if (index == 0) return 'What is the very first thing you would do? (open, find, write, call)';
  if (index == total - 1 && total > 1) return 'What is the last thing, the one that makes it finished?';
  return 'And after that?';
}

/// Gentle check on one step. Returns a hint when it looks too big, else null.
String? stepHint(String step) {
  final s = step.trim();
  if (s.isEmpty) return null;
  final words = s.split(RegExp(r'\s+')).length;
  final lower = s.toLowerCase();
  if (lower.contains(' and ') || lower.contains(' then ') || s.contains(',')) {
    return 'This sounds like two steps. Can you split it?';
  }
  if (words > 9) return 'Long step. Is there a smaller first piece?';
  if (words == 1 && !RegExp(r'^(call|email|open|text|write|find|pay|send|read|buy|ask|book|print|sign)$').hasMatch(lower)) {
    return 'Add what you do it with or to, e.g. "Open the form".';
  }
  return null;
}
