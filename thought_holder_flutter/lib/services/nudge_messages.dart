

// Writes the words for every nudge (notification, desktop toast, widget line).
// Pure Dart so the tone can be tested. Rules the copy follows:
//  - one idea per message, short enough to read at a glance
//  - say what to do and how small it is; never guilt, never "you forgot"
//  - the lock-screen version never contains the user's own words

enum NudgeKind { startHere, step, sort, capture, game, earnHeart }

class NudgeContext {
  final String? mainTitle; // the task to start with
  final String? mainReason; // e.g. "Quick to finish · due soon"
  final String? leftover; // planned on an earlier day and not done
  final bool unplanned; // nothing chosen for today
  final String? stepText; // the step to do next, when the task has steps
  final int stepNumber; // 1-based
  final int stepCount;
  final int unsorted;
  final int hearts;
  final bool allowGames;
  final int seed; // changes the wording and decides when a game is offered
  const NudgeContext({
    this.mainTitle,
    this.mainReason,
    this.leftover,
    this.unplanned = false,
    this.stepText,
    this.stepNumber = 0,
    this.stepCount = 0,
    this.unsorted = 0,
    this.hearts = 0,
    this.allowGames = true,
    this.seed = 0,
  });
}

class NudgeMessage {
  final NudgeKind kind;
  final String title;
  final String body;
  final String route;
  final String publicText; // safe to show on a locked screen
  const NudgeMessage(this.kind, this.title, this.body, this.route, this.publicText);

  Map<String, Object?> toJson() =>
      {'kind': kind.name, 'title': title, 'body': body, 'route': route, 'publicText': publicText};
}

const nudgeStartRoute = 'thoughtholder://starthere';
const nudgeCaptureRoute = 'thoughtholder://capture';
const nudgeSortRoute = 'thoughtholder://unsorted';
const nudgeGamesRoute = 'thoughtholder://games';

String _cap(String s, int max) {
  final t = s.trim().replaceAll(RegExp(r'\s+'), ' ');
  return t.length <= max ? t : '${t.substring(0, max - 1).trimRight()}…';
}

T _pick<T>(List<T> options, int seed) => options[seed.abs() % options.length];

/// A game is offered on about one nudge in four, and only when it is allowed.
bool offersGame(NudgeContext c) => c.allowGames && c.seed.abs() % 4 == 3;

/// The message for a "Start here" slot.
NudgeMessage composeStartHere(NudgeContext c) {
  if (offersGame(c)) return composeGame(c);
  final main = c.mainTitle?.trim() ?? '';
  final step = c.stepText?.trim() ?? '';
  if (step.isNotEmpty) {
    return NudgeMessage(
      NudgeKind.step,
      _pick(['Next tiny step', 'Just this one step', 'One small step'], c.seed),
      _cap(step, 90) + (c.stepCount > 1 ? '\nStep ${c.stepNumber} of ${c.stepCount}' : ''),
      nudgeStartRoute,
      'A small step is ready for you',
    );
  }
  if (main.isNotEmpty) {
    final reason = (c.mainReason ?? '').trim();
    return NudgeMessage(
      NudgeKind.startHere,
      _pick(['Start here', 'Ready when you are', 'This one first'], c.seed),
      _cap(main, 90) + (reason.isEmpty ? '' : '\n$reason'),
      nudgeStartRoute,
      'Your next step is ready',
    );
  }
  final left = c.leftover?.trim() ?? '';
  if (left.isNotEmpty) {
    return NudgeMessage(NudgeKind.startHere, 'Did you do this?', 'You said you would: ${_cap(left, 80)}',
        nudgeStartRoute, 'One from before is still open');
  }
  if (c.unplanned) {
    return const NudgeMessage(NudgeKind.startHere, 'Plan your day',
        'One small step toward a goal is enough. Tap to choose.', nudgeStartRoute, 'Plan your day');
  }
  if (c.unsorted > 0) return composeSort(c);
  return composeCapture(c);
}

NudgeMessage composeSort(NudgeContext c) {
  final n = c.unsorted;
  final take = n >= 3 ? 3 : n;
  return NudgeMessage(
    NudgeKind.sort,
    _pick(['Got 2 minutes?', 'A quick tidy', 'Small win available'], c.seed),
    n <= 0
        ? 'Nothing waiting. You are all caught up.'
        : 'Sort $take of your $n loose ${n == 1 ? 'idea' : 'ideas'}. It earns hearts for games too.',
    nudgeSortRoute,
    'A two-minute tidy is waiting',
  );
}

NudgeMessage composeCapture(NudgeContext c) {
  return NudgeMessage(
    NudgeKind.capture,
    'ThoughtHolder',
    _pick([
      'Something on your mind? Say it so you can let it go.',
      'Got a thought? Tap to capture it before it slips.',
      'Hold it here, not in your head. Tap to capture.',
    ], c.seed),
    nudgeCaptureRoute,
    'Got a thought to capture?',
  );
}

/// A short brain break. With no hearts left it points at the quick way to earn one.
NudgeMessage composeGame(NudgeContext c) {
  if (c.hearts <= 0) {
    return NudgeMessage(
      NudgeKind.earnHeart,
      'Earn a heart',
      c.unsorted > 0
          ? 'Sort ${c.unsorted >= 5 ? 5 : c.unsorted} ideas and unlock a brain game.'
          : 'Sort a few ideas and unlock a brain game.',
      nudgeSortRoute,
      'A quick sort earns you a game',
    );
  }
  return NudgeMessage(
    NudgeKind.game,
    _pick(['Brain break', 'Two-minute game', 'Stretch your brain'], c.seed),
    _pick([
      'Word Sprint, Quick Math or Memory Match? Pick one.',
      'You have ${c.hearts} ${c.hearts == 1 ? 'heart' : 'hearts'}. A quick game can clear your head.',
      'A short game, then back to it. Your hearts are ready.',
    ], c.seed ~/ 4),
    nudgeGamesRoute,
    'A short brain break is ready',
  );
}

/// The line under the app name on the home-screen widget. Without permission
/// to show words, it only describes the situation.
String widgetHeadline(NudgeContext c, {required bool showWords}) {
  final step = c.stepText?.trim() ?? '';
  final main = c.mainTitle?.trim() ?? '';
  if (step.isNotEmpty) return showWords ? 'Next: ${_cap(step, 90)}' : 'A small step is ready';
  if (main.isNotEmpty) return showWords ? 'Start: ${_cap(main, 90)}' : 'Your next step is ready';
  final left = c.leftover?.trim() ?? '';
  if (left.isNotEmpty) return showWords ? 'Did you do this? ${_cap(left, 80)}' : 'One from before is still open';
  if (c.unplanned) return 'Plan your day: one step is enough';
  if (c.unsorted > 0) return 'Sort one idea to find your next step';
  return "All clear. What's on your mind?";
}

/// Picks the wording seed for a slot so the same time of day does not repeat
/// the same words every day.
int nudgeSeed(DateTime when, int slot) =>
    when.year * 400 + when.month * 31 + when.day + slot * 7;
