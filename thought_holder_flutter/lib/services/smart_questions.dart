/// Recognises what an idea is about from its words and asks the questions a
/// helpful friend would ask. "I have to revise" -> "How will you revise?" with
/// tappable answers like "Learn the meaning of the key terms".
///
/// Pure and offline. Each answer is also a ready-made small step. To teach it a
/// new kind of task, add a [_Topic] to [_topics]; nothing else needs to change.
library;

class SmartOption {
  final String label;

  /// The small step this answer becomes when tapped.
  final String step;
  const SmartOption(this.label, this.step);
}

class SmartQuestion {
  final String topic; // e.g. "study"
  final String lead; // short sentence shown first: "Sounds like studying."
  final String question;
  final List<SmartOption> options;
  const SmartQuestion({required this.topic, required this.lead, required this.question, required this.options});
}

class _Topic {
  final String id;
  final RegExp match;
  final SmartQuestion question;
  final List<SmartQuestion> more; // follow-up questions for bigger kinds of work
  List<SmartQuestion> get all => [question, ...more];
  const _Topic(this.id, this.match, this.question, [this.more = const []]);
}

final List<_Topic> _topics = [
  _Topic(
    'study',
    RegExp(r'\b(revis\w*|study\w*|exam\w*|test|quiz|learn\w*|memori[sz]e|homework|assignment|lecture|course|chapter|syllabus)\b', caseSensitive: false),
    const SmartQuestion(
      topic: 'study',
      lead: 'Sounds like studying.',
      question: 'How will you go through it? Pick what fits.',
      options: [
        SmartOption('Learn the meaning of key terms', 'List the key terms and learn what each one means'),
        SmartOption('Do past questions', 'Do 5 past questions and check the answers'),
        SmartOption('Make flashcards', 'Make 10 flashcards for the hardest parts'),
        SmartOption('Explain it out loud', 'Explain the topic out loud as if teaching someone'),
        SmartOption('Summarise on one page', 'Write a one-page summary from memory'),
        SmartOption('Read it once', 'Read the chapter once and mark what is unclear'),
      ],
    ),
  ),
  _Topic(
    'write',
    RegExp(r'\b(write|draft|essay|report|article|blog|proposal|cover letter|presentation|slides|document)\b', caseSensitive: false),
    const SmartQuestion(
      topic: 'write',
      lead: 'Sounds like writing something.',
      question: 'Which part is hardest to start?',
      options: [
        SmartOption('Decide who it is for', 'Write one line: who is this for and what should they do after?'),
        SmartOption('List the main points', 'List the 3 main points as bullets'),
        SmartOption('Write a messy first draft', 'Set a 15 minute timer and write a messy first draft'),
        SmartOption('Only the opening line', 'Write just the first sentence'),
        SmartOption('Edit what I have', 'Read it out loud and fix what sounds wrong'),
      ],
    ),
  ),
  _Topic(
    'contact',
    RegExp(r'\b(call|phone|ring|email|e-mail|text|message|reply|respond|ask|follow up|contact)\b', caseSensitive: false),
    const SmartQuestion(
      topic: 'contact',
      lead: 'Sounds like contacting someone.',
      question: 'What would make it easier?',
      options: [
        SmartOption('Write what I want to say', 'Write the one thing I need to say or ask'),
        SmartOption('Find their number or address', 'Find their number or email'),
        SmartOption('Pick a time to do it', 'Choose a time today to contact them'),
        SmartOption('Just send a short message', 'Send a two line message'),
      ],
    ),
  ),
  _Topic(
    'buy',
    RegExp(r'\b(buy|purchase|order|shop|shopping|groceries|get some|pick up)\b', caseSensitive: false),
    const SmartQuestion(
      topic: 'buy',
      lead: 'Sounds like buying something.',
      question: 'What do you still need to decide?',
      options: [
        SmartOption('Write the exact list', 'Write the exact list of what to get'),
        SmartOption('Set a budget', 'Decide the most I will spend'),
        SmartOption('Compare two options', 'Compare two options and pick one'),
        SmartOption('Choose where and when', 'Decide where to buy it and when'),
      ],
    ),
    [
      SmartQuestion(
        topic: 'buy',
        lead: 'Before you pay.',
        question: 'Tap what to check.',
        options: [
          SmartOption('Is the seller real?', 'Check the seller is real: reviews, a number that answers'),
          SmartOption('Warranty and returns', 'Ask about warranty and returns'),
          SmartOption('Delivery cost and time', 'Check the delivery cost and how long it takes'),
          SmartOption('Pay safely and keep proof', 'Pay with a trusted method and keep the receipt or confirmation'),
        ],
      ),
    ],
  ),
  _Topic(
    'admin',
    RegExp(r'\b(pay|bill|invoice|tax|form|renew|register|apply|application|appointment|book|booking|appoint|insurance|visa|passport)\b', caseSensitive: false),
    const SmartQuestion(
      topic: 'admin',
      lead: 'Sounds like paperwork or a booking.',
      question: 'What is blocking you?',
      options: [
        SmartOption('Gather what I need', 'Gather the documents, numbers or login I need'),
        SmartOption('Find the right page or office', 'Find the right website, office or number'),
        SmartOption('Check the deadline', 'Check the deadline and write it down'),
        SmartOption('Do the first form field', 'Open the form and fill in just the first part'),
      ],
    ),
  ),
  _Topic(
    'home',
    RegExp(r'\b(clean|tidy|declutter|organi[sz]e|room|desk|sort out)\b', caseSensitive: false),
    const SmartQuestion(
      topic: 'home',
      lead: 'Sounds like tidying up.',
      question: 'How do you want to tackle it?',
      options: [
        SmartOption('Start with one spot', 'Pick one small spot and clear only that'),
        SmartOption('10 minute timer', 'Set a 10 minute timer and tidy until it rings'),
        SmartOption('Bin first', 'Put all the rubbish in a bag first'),
        SmartOption('Put things where they live', 'Put 10 things back where they belong'),
      ],
    ),
  ),
  _Topic(
    'health',
    RegExp(r'\b(exercise|gym|workout|run|running|walk|stretch|yoga|sleep|diet|doctor|medicine|meditat\w*|drink water)\b', caseSensitive: false),
    const SmartQuestion(
      topic: 'health',
      lead: 'Sounds like looking after yourself.',
      question: 'What is the smallest version you would actually do?',
      options: [
        SmartOption('Get ready (clothes, shoes, space)', 'Get my clothes, shoes or space ready'),
        SmartOption('Just 5 minutes', 'Do it for 5 minutes only'),
        SmartOption('Pick the time and place', 'Decide exactly when and where'),
        SmartOption('Tell someone', 'Tell a friend so they can check on me'),
      ],
    ),
  ),
  _Topic(
    'make',
    RegExp(r'\b(build|make|create|design|code|fix|repair|install|setup|set up|debug|launch|start a|project)\b', caseSensitive: false),
    const SmartQuestion(
      topic: 'make',
      lead: 'Sounds like making or fixing something.',
      question: 'Where are you stuck?',
      options: [
        SmartOption('Define what finished looks like', 'Write one sentence: what does finished look like?'),
        SmartOption('List what I need', 'List the tools, files or info I need'),
        SmartOption('Do the smallest first piece', 'Do the smallest piece that works'),
        SmartOption('Find an example', 'Find one example to copy from'),
      ],
    ),
  ),
  _Topic(
    'plan',
    RegExp(r'\b(plan|trip|travel|holiday|event|party|meeting|schedule|organi[sz]e an?|wedding|birthday)\b', caseSensitive: false),
    const SmartQuestion(
      topic: 'plan',
      lead: 'Sounds like planning something.',
      question: 'What needs deciding first?',
      options: [
        SmartOption('Date and time', 'Pick the date and time'),
        SmartOption('Who is coming or involved', 'List who is involved'),
        SmartOption('Budget', 'Decide the budget'),
        SmartOption('Where', 'Decide where it happens'),
      ],
    ),
  ),
  _Topic(
    'pack',
    RegExp(r'\b(pack|packing|suitcase|luggage|bags?|move house|moving house|relocat\w*)\b', caseSensitive: false),
    const SmartQuestion(
      topic: 'pack',
      lead: 'Sounds like packing.',
      question: 'What will make packing easy?',
      options: [
        SmartOption('Know the days and weather', 'Check the weather and how many days I will be away'),
        SmartOption('Write the list in groups', 'Write the list in groups: clothes, toiletries, electronics, documents'),
        SmartOption('Lay out clothes per day', 'Lay out one set of clothes for each day'),
        SmartOption('Pack the must-haves first', 'Pack documents, money, medicine and chargers first'),
        SmartOption('Last walk-through', 'Do a last walk-through: lights, windows, door, keys'),
      ],
    ),
    [
      SmartQuestion(
        topic: 'pack',
        lead: 'Things people forget.',
        question: 'Tap any you need to remember.',
        options: [
          SmartOption('ID or passport', 'Put my ID or passport where I can reach it'),
          SmartOption('Chargers and power bank', 'Pack phone charger and power bank'),
          SmartOption('Medicine', 'Pack my medicine'),
          SmartOption('Money and Mobile Money', 'Check I have cash and Mobile Money credit'),
          SmartOption('Tell someone my plan', 'Tell someone where I am going and when I return'),
        ],
      ),
    ],
  ),
  _Topic(
    'cook',
    RegExp(r'\b(cook\w*|meal|recipe|dinner|lunch|breakfast|bake|baking|kitchen|prep food|jollof|stew|soup)\b', caseSensitive: false),
    const SmartQuestion(
      topic: 'cook',
      lead: 'Sounds like cooking.',
      question: 'Which part needs a plan?',
      options: [
        SmartOption('Choose and read the recipe', 'Pick the recipe and read it all the way through'),
        SmartOption('Check what I already have', 'Check which ingredients I already have'),
        SmartOption('List what to buy', 'Write what is missing and buy it'),
        SmartOption('Measure everything first', 'Take out and measure all ingredients before starting'),
        SmartOption('Longest part first', 'Start the part that takes longest to cook first'),
        SmartOption('Clean as I go', 'Wash bowls and wipe the counter while it cooks'),
      ],
    ),
    [
      SmartQuestion(
        topic: 'cook',
        lead: 'Stay safe and tidy.',
        question: 'Tap what you want to remember.',
        options: [
          SmartOption('Taste and adjust', 'Taste it and fix the seasoning'),
          SmartOption('Wash hands after raw meat', 'Wash hands and the board after touching raw meat'),
          SmartOption('Turn the stove or gas off', 'Check the stove or gas is off when done'),
          SmartOption('Store leftovers', 'Put leftovers in a container and in the fridge'),
        ],
      ),
    ],
  ),
  _Topic(
    'wash',
    RegExp(r'\b(laundry|wash\w*|dishes|clothes|iron\w*|fold\w*|hang)\b', caseSensitive: false),
    const SmartQuestion(
      topic: 'wash',
      lead: 'Sounds like washing.',
      question: 'Walk through it:',
      options: [
        SmartOption('Sort lights, darks, delicates', 'Sort clothes into lights, darks and delicates'),
        SmartOption('Check pockets and labels', 'Check pockets and the care labels'),
        SmartOption('Start the wash and set a timer', 'Start the wash and set a timer so it does not sit wet'),
        SmartOption('Hang or dry it', 'Hang or dry the clothes before they smell'),
        SmartOption('Fold and put away', 'Fold and put the clothes away'),
        SmartOption('Dishes: scrape and soak', 'Scrape the plates and soak the greasy pots'),
      ],
    ),
  ),
  _Topic(
    'software',
    RegExp(r'\b(software|app|apps|website|web ?site|web|site|api|bug|deploy\w*|coding|program\w*|flutter|react|python|repo|github|backend|frontend|release|ship|launch)\b', caseSensitive: false),
    const SmartQuestion(
      topic: 'software',
      lead: 'Software project. Order of work: Design, Content, Build, Security, Test, Ship, Review.',
      question: 'Which part are you on? Tap what is next.',
      options: [
        SmartOption('Say what it is in one sentence', 'Write one sentence: what does this do and who is it for?'),
        SmartOption('Sketch the main screen', 'Sketch the main screen and pick 3 or 4 colours'),
        SmartOption('Build the main task end to end', 'Build the main task so it works end to end'),
        SmartOption('Move secrets out of the code', 'Move keys and passwords into environment variables'),
        SmartOption('.gitignore and README', 'Add a .gitignore and a README: what it is, how to run it, limits'),
        SmartOption('Test from a fresh start', 'Test from a fresh start: new browser or phone'),
        SmartOption('Test no internet and bad input', 'Try it with no internet and with bad input'),
      ],
    ),
    [
      SmartQuestion(
        topic: 'software',
        lead: 'Attacker hat: how would I break it?',
        question: 'Tap the checks you will do.',
        options: [
          SmartOption('Server checks who the user is', 'Check every endpoint verifies the user on the server'),
          SmartOption('Safe database queries', 'Make sure database queries use parameters, not string joining'),
          SmartOption('Try nasty input on my forms', "Try ' \" <script> and very long input on my own forms"),
          SmartOption('Check the packages are real', 'Check every package AI suggested really exists'),
          SmartOption('Run an audit', 'Run npm audit or pip-audit and fix serious issues'),
          SmartOption('Debug off, errors hidden', 'Turn debug mode off and hide stack traces from users'),
        ],
      ),
      SmartQuestion(
        topic: 'software',
        lead: 'Ship day.',
        question: 'Before you ship, tap what is left.',
        options: [
          SmartOption('Stop adding features', 'Freeze: stop adding features'),
          SmartOption('Clean test data and debug code', 'Remove test data, debug code and unused files'),
          SmartOption('Read the AI-written parts', 'Read every AI-written part and explain what it does'),
          SmartOption('Try it as a stranger', 'Ask someone new to try it for 5 minutes'),
          SmartOption('Tag the version and back up', 'Tag the version, back it up and note how to roll back'),
          SmartOption('Watch the first hour', 'Watch the logs for the first hour after shipping'),
        ],
      ),
    ],
  ),
  _Topic(
    'hardware',
    RegExp(r'\b(embedded|arduino|esp32|esp8266|raspberry|pi|sensor|circuit|firmware|microcontroller|solder\w*|pcb|iot|lora|ble|hardware|breadboard|relay|servo|motor)\b', caseSensitive: false),
    const SmartQuestion(
      topic: 'hardware',
      lead: 'Hardware project. Power first, then firmware.',
      question: 'Which electrical check is next?',
      options: [
        SmartOption('Draw the schematic and pin map', 'Draw the schematic and write the pin map'),
        SmartOption('Check 3.3V vs 5V', 'Check every part is 3.3V or 5V compatible'),
        SmartOption('Add up the current', 'Add up peak current of every part and compare to the supply'),
        SmartOption('Motors on their own power', 'Power motors and servos separately with a common ground'),
        SmartOption('Protect against spikes', 'Add flyback diodes on motors and relays'),
        SmartOption('Battery safety', 'Check the battery protection and the right charger'),
      ],
    ),
    [
      SmartQuestion(
        topic: 'hardware',
        lead: 'Firmware.',
        question: 'Which of these is missing?',
        options: [
          SmartOption('Watchdog timer', 'Turn on the watchdog timer'),
          SmartOption('No long delays', 'Replace long delay() calls with non-blocking code'),
          SmartOption('Debounce and filter', 'Debounce buttons and filter noisy readings'),
          SmartOption('Sensor unplugged', 'Make sure an unplugged sensor does not crash it'),
          SmartOption('Reconnect Wi-Fi', 'Add Wi-Fi reconnect with back-off'),
          SmartOption('Secrets out of the code', 'Move the Wi-Fi password and keys out of the code'),
          SmartOption('Print version at boot', 'Print the firmware version at boot'),
        ],
      ),
      SmartQuestion(
        topic: 'hardware',
        lead: 'Before it goes in place.',
        question: 'Tap what you still need to do.',
        options: [
          SmartOption('Run it 24 to 72 hours', 'Run it in the real place for 24 to 72 hours'),
          SmartOption('Check heat', 'Check heat after an hour of running'),
          SmartOption('Unique password per device', 'Give each device its own password, no defaults'),
          SmartOption('Status light', 'Add a status LED for power, connected and error'),
          SmartOption('Photograph the wiring', 'Take photos of the wiring and label the wires'),
        ],
      ),
    ],
  ),
  _Topic(
    'robotics',
    RegExp(r'\b(robot\w*|drone|rover|chassis|autonomous|yolo|navigation|e-?stop|lidar)\b', caseSensitive: false),
    const SmartQuestion(
      topic: 'robotics',
      lead: 'Robotics. Safety comes first.',
      question: 'Tap the safety steps you still need.',
      options: [
        SmartOption('Physical emergency stop', 'Add a physical emergency stop that cuts motor power'),
        SmartOption('Stop if something fails', 'Make the robot stop if a sensor or connection fails'),
        SmartOption('Test on a stand first', 'Test with the wheels off the ground first'),
        SmartOption('Limit speed near people', 'Limit speed and force near people'),
        SmartOption('Clear area, e-stop ready', 'First run in a clear area with someone ready at the e-stop'),
      ],
    ),
    [
      SmartQuestion(
        topic: 'robotics',
        lead: 'Sensing and testing.',
        question: 'What will you check next?',
        options: [
          SmartOption('Calibrate and save values', 'Calibrate the sensors and save the values'),
          SmartOption('Test the camera in all light', 'Test the camera in sun, shade and dark'),
          SmartOption('Count false alarms and misses', 'Measure false positives and misses on real examples'),
          SmartOption('Lost or stuck behaviour', 'Decide what it does when lost or stuck'),
          SmartOption('Pass or fail goals', 'Write pass or fail goals: speed, accuracy, battery life'),
          SmartOption('Backup demo', 'Record a backup demo video'),
        ],
      ),
    ],
  ),
  _Topic(
    'data',
    RegExp(r'\b(dataset|data|notebook|model|churn|machine learning|ml|dashboard|chart|pandas|analysis|analytics|train\w*)\b', caseSensitive: false),
    const SmartQuestion(
      topic: 'data',
      lead: 'Data or AI project.',
      question: 'Which step is next?',
      options: [
        SmartOption('Note the data source and licence', 'Write down where the data comes from and its licence'),
        SmartOption('Clean and note the steps', 'Clean the data and write the steps down so they can be repeated'),
        SmartOption('Split train and test first', 'Split train and test before any scaling'),
        SmartOption('Simple baseline first', 'Build a simple baseline model to compare against'),
        SmartOption('Right metric', 'Pick a metric that fits (precision, recall, F1), not just accuracy'),
        SmartOption('Label the charts', 'Give every chart a title, labelled axes and units'),
        SmartOption('Rerun from a clean start', 'Run the notebook top to bottom from a clean kernel'),
        SmartOption('Recheck key numbers', 'Recompute the key numbers a second way'),
      ],
    ),
  ),
];

/// Questions that fit the words in [text], best match first (at most [max]).
List<SmartQuestion> smartQuestionsFor(String text, {int max = 3}) {
  final t = text.trim();
  if (t.isEmpty) return const [];
  final scored = <MapEntry<_Topic, int>>[];
  for (final topic in _topics) {
    final n = topic.match.allMatches(t).length;
    if (n > 0) scored.add(MapEntry(topic, n));
  }
  // More matching words first; ties go to the later, more specific topic (sort is not stable, so break ties by index).
  scored.sort((a, b) {
    final c = b.value.compareTo(a.value);
    return c != 0 ? c : _topics.indexOf(b.key).compareTo(_topics.indexOf(a.key));
  });
  // Best topic first; its follow-up questions come before the next topic.
  return scored.expand((e) => e.key.all).take(max).toList();
}

/// All topic ids, so tests and docs can list what is covered.
List<String> smartTopicIds() => _topics.map((t) => t.id).toList();
