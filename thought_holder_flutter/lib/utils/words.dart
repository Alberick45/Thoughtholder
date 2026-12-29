/// The lines that change on Today and the widget. One place to add more.
/// Rules: short, warm or playful, never cruel, and nothing harsh late at night.
/// Keep the day lists about the same length, so the moods stay mixed to the end.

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
  'Pick one. Any one. Go.',
  'Make it smaller. Smaller. Now do that.',
  'You can start in the middle.',
  'Write one line. The next one gets easier.',
  'Not ready? Start anyway, gently.',
  'Clear one small thing and look again.',
  'What takes less than five minutes? That one.',
  'A messy start is still a start.',
  'Name the first move. Then make it.',
  'Put the rest down. Hold just this.',
  'Begin with what is already in front of you.',
  'You only have to do the first bit.',
  'Set a timer for ten. See what happens.',
  'Cannot choose? Take the top one.',
  'Get the file open. The rest follows.',
  'Start with the part you like.',
  'Try it for one song.',
  'No perfect moment is coming. This one will do.',
  'Ask what is next, not what is left.',
  'First step, then coffee. Or coffee, then first step.',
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
  'You had a good reason to start "{goal}".',
  'What is the smallest next step for "{goal}"?',
  '"{goal}" is still yours. Pick it up.',
  'Give "{goal}" the first bit of your energy.',
  'Been a while? "{goal}" does not mind.',
  'One small win for "{goal}" today.',
  'Picture "{goal}" finished. Now take one step.',
  'What is blocking "{goal}"? Write it down.',
  '"{goal}" is closer than when you began.',
  'Leave "{goal}" a little better than you found it.',
  'Who could help you with "{goal}"?',
  'Today could be a "{goal}" day.',
  '"{goal}" started as a thought. Look at it now.',
  'Fix one tiny thing in "{goal}".',
  'Tell someone about "{goal}" today.',
  'Five quiet minutes with "{goal}"?',
  'What did you last do on "{goal}"? Go from there.',
  '"{goal}" grows when you visit.',
  'You do not have to finish "{goal}" today. Just touch it.',
  'What would make "{goal}" fun again?',
  'Somebody will be glad you made "{goal}".',
  'Got an idea for "{goal}"? Catch it now.',
  'Say hello to "{goal}". See where it goes.',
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
  'You have figured things out before.',
  'Slow progress is still progress.',
  'A bad morning is not a bad day.',
  'You know more than you did last month.',
  'It is fine to learn this as you go.',
  'Your ideas are worth writing down.',
  'You kept going. That matters.',
  'Nobody sees all the work. You did it anyway.',
  'You can do this one piece at a time.',
  'Asking for help is a strong move.',
  'Mistakes mean you are making something.',
  'You do not have to earn a break.',
  'Missed yesterday? Today is open.',
  'You are better at this than you think.',
  'Your pace is a good pace.',
  'You can be tired and still be doing well.',
  'Look how far you have carried this.',
  'You are trying, and it shows.',
  'It does not have to be easy to be going well.',
  'There is room for you to get this wrong first.',
];

const pushWords = [
  "Life won't wait. See what to do.",
  'Today is a good day to move one thing.',
  'Less wishing, one step.',
  'Your goals are up. Are you?',
  'The best time was earlier. The next best is now.',
  'Do it now, thank yourself tonight.',
  'One step before the day runs off.',
  'You said you would. Here is your chance.',
  'Enough thinking. Try it.',
  'Do the one you keep skipping.',
  'Give it twenty honest minutes.',
  'Make today the day it moves.',
  'Stop polishing the plan. Use it.',
  'Finish one before you open another.',
  'Hard thing first. Then the day is yours.',
  'You have the time. Point it at something.',
  'Later is getting crowded. Do one now.',
  'Up you get. One thing.',
  'Do not wait for the mood. Bring it with you.',
  'Turn one idea into one action.',
  'Somebody has to do it. You look free.',
  'Close the extra tabs. Pick one.',
  'Give tonight something to be proud of.',
  'Ship the small version.',
  'The clock is moving. Move with it.',
  'Decide, then do. In that order, today.',
  'Make a dent in it.',
  'Your excuse is good. Your goal is better.',
  'Halfway is a fine place to push from.',
  'One real step beats ten good intentions.',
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
  'Breaking news: local legend does one task.',
  'This task has been left on read.',
  'Achievement nearby: Did The Thing.',
  'Your bed says stay. Your bed is biased.',
  'Checking the fridge again will not finish this.',
  'Loading motivation... or just start without it.',
  'Main character energy. Side quest first.',
  'You opened the app. Suspiciously productive.',
  'Tidying your desk is not the task. Nice try.',
  'Even your charger is putting in more hours.',
  'Your group chat will survive ten minutes.',
  'Tutorial number nine will not do it for you.',
  'Have you tried turning yourself off and on again?',
  'That task is not a snake. You can touch it.',
  'Do it before your brain finds out.',
  'Your tabs are having a meeting about you.',
  'Quick, do one before the snacks call.',
  'Someone should do this. Looks around. Oh, hi.',
  'Boss level: replying to that one message.',
  'New trend: finishing things. Be early.',
  'Less loading screen, more game.',
];

/// From 10 pm to 5 am.
const nightWords = [
  'It is late. Rest counts too.',
  'Write it down and let it wait till morning.',
  'Tomorrow has room for this.',
  'You did enough to sleep.',
  'Park the thought. Sleep well.',
  'The list will keep. You need rest.',
  'Put it here, then put the phone down.',
  'Nothing here needs you right now.',
  'Let today be finished.',
  'Your ideas are safe here. Good night.',
  'Things look lighter after sleep.',
  'One slow breath. That is all for now.',
  'You can stop here. It is a good place.',
  'Still up? Be gentle with yourself.',
  'Leave a note for morning you.',
  'Quiet hours. No catching up needed.',
  'Whatever is left can be left.',
  'Name one good thing from today. Then rest.',
  'Dim the screen. Let the day go.',
  'Sleep is part of the work.',
];

/// Lines change this often.
const wordsChangeEvery = Duration(minutes: 5);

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

/// What the widget's main button says. Tapping it opens Today.
const actionWords = [
  'Start here',
  "See what's next",
  'Show me one step',
  'Do the next thing',
  "Let's begin",
  'Move one thing',
  'I have five minutes',
  'Where do I start?',
  'Pick up where I left off',
  'One small step',
];

/// Button labels: action words, with a short encouraging sentence between them.
List<String> buttonLines() {
  final short = [...affirmWords, ...startWords].where((l) => l.length <= 30).toList();
  return [
    for (var i = 0; i < short.length; i++) ...[actionWords[i % actionWords.length], short[i]],
  ];
}
