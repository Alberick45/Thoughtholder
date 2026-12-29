/// The lines that change on Today and the widget. One place to add more.
/// Rules: short, warm or playful, never cruel, and nothing harsh late at night.

const startWords = [
  "Don't know where to start? Start here.",
  'Lost? Pick the smallest thing.',
  'You do not need a plan. You need one step.',
  'Too much in your head? Look at just one.',
  'Start badly. Fix it later.',
  'Two minutes. Then decide if you go on.',
  'Stuck? Do the easy part first.',
  'One thing. Not everything.',
  'Where to begin? Right below.',
  'Open it. That counts as starting.',
];

/// {goal} is one of the person's own projects.
const goalWords = [
  'You want "{goal}". See what is next.',
  '"{goal}" moves one small step at a time.',
  'What would help "{goal}" today?',
  'Remember "{goal}"? It remembers you.',
  'Ten minutes for "{goal}"?',
  'Future you is waiting on "{goal}".',
  '"{goal}" does not need a big day. Just a step.',
];

const affirmWords = [
  'You have started harder things than this.',
  'Small steps still count.',
  'You are allowed to go slowly.',
  'Showing up is the hard part, and you are here.',
  'Done is kinder than perfect.',
  'You can begin again at any hour.',
  'What you do today adds up.',
  'You are building something, even on quiet days.',
  'Be proud of the last step you took.',
  'You are not behind. You are here.',
];

const pushWords = [
  "Life won't wait. See what to do.",
  'Today is a good day to move one thing.',
  'Less wishing, one step.',
  'Your goals are up. Are you?',
  'The best time was earlier. The next best is now.',
  'Do it now, thank yourself tonight.',
  'One step before the day runs off.',
];

const funnyWords = [
  'Right... TikTok again? Change first, scroll after.',
  'The next episode can wait. This takes five minutes.',
  'Your phone is in your hand anyway. Just saying.',
  'Scrolling is not a goal. We checked.',
  'Plot twist: you do the thing.',
  'Season 1 of your life is airing now.',
  'Your to-do list misses you. It is getting weird.',
  'One task, then all the cat videos you like.',
  'The algorithm can wait. You cannot be replaced.',
];

/// From 10 pm to 5 am.
const nightWords = [
  'It is late. Rest counts too.',
  'Write it down and let it wait till morning.',
  'Tomorrow has room for this.',
  'You did enough to sleep.',
  'Park the thought. Sleep well.',
];

/// Lines change this often.
const wordsChangeEvery = Duration(hours: 3);

bool isNight(DateTime t) => t.hour >= 22 || t.hour < 5;

/// The day's rotation, mixed so that two lines in a row are of different moods.
/// [own] are the person's own short notes to revisit.
List<String> dayLines({List<String> goals = const [], List<String> own = const [], bool cheeky = true}) {
  final goalLines = goals.isEmpty
      ? const <String>[]
      : [for (var i = 0; i < goalWords.length; i++) goalWords[i].replaceAll('{goal}', goals[i % goals.length])];
  final pools = [
    startWords,
    goalLines,
    affirmWords,
    if (cheeky) pushWords,
    own,
    if (cheeky) funnyWords,
  ].where((p) => p.isNotEmpty).toList();
  final longest = pools.fold<int>(0, (n, p) => p.length > n ? p.length : n);
  return [
    for (var i = 0; i < longest; i++)
      for (final p in pools)
        if (i < p.length) p[i],
  ];
}

/// The line to show at [now]; [skip] moves on when the person asks for another.
String lineFor(DateTime now,
    {List<String> goals = const [], List<String> own = const [], bool cheeky = true, int skip = 0}) {
  final lines = isNight(now) ? nightWords : dayLines(goals: goals, own: own, cheeky: cheeky);
  final slot = now.millisecondsSinceEpoch ~/ wordsChangeEvery.inMilliseconds;
  return lines[(slot + skip) % lines.length];
}
