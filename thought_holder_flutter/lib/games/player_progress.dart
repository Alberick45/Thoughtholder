import 'dart:math';

/// Experience, levels, and the words people share. All pure so it can be tested.

/// Where someone without the app can get it.
const appDownloadUrl = 'https://github.com/Alberick45/Thoughtholder/releases/latest';

/// Name and how to say a score, for every game that keeps one.
const gameInfo = <String, ({String name, String unit})>{
  'memory_6': (name: 'Memory Match (small)', unit: 'points'),
  'memory_8': (name: 'Memory Match (medium)', unit: 'points'),
  'memory_10': (name: 'Memory Match (large)', unit: 'points'),
  'pattern_echo': (name: 'Pattern Echo', unit: 'rounds'),
  'block_stack': (name: 'Block Stack', unit: 'points'),
  'lane_racer': (name: 'Lane Racer', unit: 'points'),
  'word_sprint': (name: 'Word Sprint', unit: 'right'),
  'spell_check': (name: 'Spell Check', unit: 'right'),
  'unscramble': (name: 'Unscramble', unit: 'right'),
  'quick_math': (name: 'Quick Math', unit: 'right in 60s'),
  'number_series': (name: 'Number Series', unit: 'right'),
  'fast_fingers': (name: 'Fast Fingers', unit: 'hits'),
  'odd_letter': (name: 'Odd Letter', unit: 'found'),
  'algorithm_quest': (name: 'Algorithm Quest', unit: 'levels cleared'),
  'robot_arena': (name: 'Robot Missions', unit: 'levels cleared'),
  'empathy': (name: 'Walk in Their Shoes', unit: 'right'),
  'process_lab': (name: 'Process Lab', unit: 'steps designed'),
  'task_sprint': (name: 'Task Sprint', unit: 'tasks done'),
};

String gameName(String id) => gameInfo[id]?.name ?? id;

/// XP for one finished game: 10 for showing up, plus a little for how well it went.
int xpFor(String gameId, int score) {
  const base = 10;
  final s = max(0, score);
  switch (gameId) {
    case 'word_sprint':
    case 'spell_check':
    case 'unscramble':
    case 'number_series':
      return base + min(30, s * 3);
    case 'empathy':
      return base + min(32, s * 4);
    case 'quick_math':
    case 'fast_fingers':
      return base + min(40, s);
    case 'odd_letter':
      return base + min(40, s * 2);
    case 'pattern_echo':
      return base + min(40, s * 4);
    case 'block_stack':
    case 'lane_racer':
      return base + min(40, s ~/ 20);
    case 'process_lab':
      return base + min(40, s * 3);
    case 'task_sprint':
      return base + min(40, s * 8);
    case 'robot_arena':
      return base + min(40, s ~/ 2); // score is how many levels are cleared
    case 'algorithm_quest':
      return base + min(40, s * 5); // score is the level just cleared
    default:
      return base + min(40, s ~/ 10);
  }
}

/// What happened when a game finished, so the screen can celebrate it.
class GameAward {
  final int xp;
  final int level;
  final bool leveledUp;
  final bool newBest;
  const GameAward({this.xp = 0, this.level = 1, this.leveledUp = false, this.newBest = false});
}

String shareResultText(String gameId, int score, int level, String title) {
  final info = gameInfo[gameId];
  final unit = info == null ? '' : ' ${info.unit}';
  return '\u{1F9E0} I just got $score$unit in ${gameName(gameId)}!\n'
      'Level $level $title on ThoughtHolder. Think you can beat me? \u{1F447}\n'
      '$appDownloadUrl';
}

String shareLevelText(int level, String title) {
  return '\u{1F31F} Level $level $title on ThoughtHolder: '
      'brain games plus an idea catcher for busy minds.\n'
      'Come play with me \u{1F447}\n$appDownloadUrl';
}

/// A whole scorecard in plain text, so two people can compare without internet.
String scorecardText(int level, String title, int xp, Map<String, int> bests) {
  final lines = <String>[
    'ThoughtHolder scorecard',
    'Level $level · $title · $xp XP',
    '',
  ];
  for (final e in gameInfo.entries) {
    final b = bests[e.key] ?? 0;
    if (b > 0) lines.add('${e.value.name}: $b ${e.value.unit}');
  }
  if (lines.length == 3) lines.add('No scores yet. Play a game!');
  lines
    ..add('')
    ..add('\u{1F3C6} Beat my scores! Get the app \u{1F447}')
    ..add(appDownloadUrl);
  return lines.join('\n');
}
