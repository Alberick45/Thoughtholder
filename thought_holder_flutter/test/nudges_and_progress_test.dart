import 'package:flutter_test/flutter_test.dart';
import 'package:thought_holder_flutter/games/player_progress.dart';
import 'package:thought_holder_flutter/services/nudge_messages.dart';
import 'package:thought_holder_flutter/services/nudge_planner.dart';
import 'package:thought_holder_flutter/utils/sub_steps.dart';

void main() {
  group('reordering steps', () {
    test('moves a step the way ReorderableListView reports it', () {
      expect(reorderList(['a', 'b', 'c', 'd'], 0, 3), ['b', 'c', 'a', 'd']); // drag a below c
      expect(reorderList(['a', 'b', 'c', 'd'], 3, 0), ['d', 'a', 'b', 'c']);
      expect(reorderList(['a', 'b', 'c'], 1, 3), ['a', 'c', 'b']); // to the very end
      expect(reorderList(['a', 'b', 'c'], 1, 1), ['a', 'b', 'c']);
    });
    test('bad indexes change nothing and the input is never edited', () {
      final src = ['a', 'b'];
      expect(reorderList(src, 5, 0), ['a', 'b']);
      reorderList(src, 0, 2);
      expect(src, ['a', 'b']);
    });
    test('finished steps stay put and progress is kept', () {
      final r = joinSteps(['done1', 'done2'], ['  later ', '', 'now']);
      expect(r.steps, ['done1', 'done2', 'later', 'now']);
      expect(r.nextIndex, 2);
    });
  });

  group('nudge wording', () {
    const base = NudgeContext(mainTitle: 'Email the landlord', mainReason: 'Quick to finish', unsorted: 4, hearts: 3);

    test('a step is shown on its own with where you are', () {
      final m = composeStartHere(const NudgeContext(
          mainTitle: 'Tax return', stepText: 'Find last year\'s form', stepNumber: 2, stepCount: 4, allowGames: false));
      expect(m.kind, NudgeKind.step);
      expect(m.body, contains('Find last year\'s form'));
      expect(m.body, contains('Step 2 of 4'));
      expect(m.route, nudgeStartRoute);
    });

    test('the lock-screen text never contains the user\'s words', () {
      for (var seed = 0; seed < 12; seed++) {
        final m = composeStartHere(NudgeContext(
            mainTitle: 'secret plan', stepText: 'secret step', stepNumber: 1, stepCount: 2, hearts: 2, seed: seed));
        expect(m.publicText.toLowerCase(), isNot(contains('secret')));
      }
    });

    test('with no task it falls back to sorting, then to capture', () {
      expect(composeStartHere(const NudgeContext(unsorted: 7, allowGames: false)).kind, NudgeKind.sort);
      expect(composeStartHere(const NudgeContext(allowGames: false)).kind, NudgeKind.capture);
    });

    test('long text is trimmed and titles stay short', () {
      final m = composeStartHere(NudgeContext(mainTitle: 'x' * 400, allowGames: false));
      expect(m.body.length, lessThan(140));
      expect(m.title.length, lessThan(30));
    });

    test('a game is offered about one time in four and only when allowed', () {
      var games = 0;
      for (var seed = 0; seed < 400; seed++) {
        final m = composeStartHere(NudgeContext(mainTitle: 'Task', hearts: 3, seed: seed));
        if (m.kind == NudgeKind.game) {
          games++;
          expect(m.route, nudgeGamesRoute);
        }
        expect(composeStartHere(NudgeContext(mainTitle: 'Task', hearts: 3, allowGames: false, seed: seed)).kind,
            isNot(NudgeKind.game));
      }
      expect(games, 100);
    });

    test('with no hearts the game nudge points at sorting to earn one', () {
      final m = composeGame(const NudgeContext(unsorted: 9, hearts: 0));
      expect(m.kind, NudgeKind.earnHeart);
      expect(m.route, nudgeSortRoute);
      expect(m.body, contains('Sort 5'));
    });

    test('the wording never nags', () {
      final all = <String>[];
      for (var seed = 0; seed < 40; seed++) {
        for (final c in [
          NudgeContext(mainTitle: 'a', hearts: 2, seed: seed),
          NudgeContext(unsorted: 3, seed: seed),
          NudgeContext(seed: seed),
        ]) {
          final m = composeStartHere(c);
          all.add('${m.title} ${m.body} ${m.publicText}'.toLowerCase());
        }
      }
      for (final text in all) {
        for (final bad in ['forgot', 'overdue', 'you still', 'don\'t forget', 'failed', 'behind']) {
          expect(text.contains(bad), isFalse, reason: text);
        }
      }
    });

    test('widget headline hides words unless allowed', () {
      const c = NudgeContext(mainTitle: 'Pay rent', stepText: 'Open the bank app');
      expect(widgetHeadline(c, showWords: true), contains('Open the bank app'));
      expect(widgetHeadline(c, showWords: false), isNot(contains('bank')));
      expect(widgetHeadline(const NudgeContext(unsorted: 1), showWords: false), 'Sort one idea to find your next step');
      expect(widgetHeadline(const NudgeContext(), showWords: false), isNotEmpty);
    });
  });

  group('planning nudges for the phone', () {
    final now = DateTime(2026, 3, 10, 8, 30); // a Tuesday morning
    List<PlannedNudge> plan({
      String start = 'thrice',
      String capture = 'thrice',
      List<String> st = const ['09:00', '14:00', '19:00'],
      List<String> ct = const ['11:00', '16:00', '20:00'],
      String qs = '21:00',
      String qe = '08:00',
      int days = 2,
    }) =>
        planNudges(
          now: now,
          startFrequency: start,
          startTimes: st,
          captureFrequency: capture,
          captureTimes: ct,
          quietStart: qs,
          quietEnd: qe,
          base: const NudgeContext(mainTitle: 'Task', hearts: 2),
          days: days,
        );

    test('never more than 3 a day, in time order, none in the past', () {
      final p = plan();
      expect(p, isNotEmpty);
      for (var d = 0; d < 2; d++) {
        final day = DateTime(2026, 3, 10 + d);
        final today = p.where((n) => n.at.day == day.day).toList();
        expect(today.length, lessThanOrEqualTo(3));
        for (var i = 1; i < today.length; i++) {
          expect(today[i].at.isAfter(today[i - 1].at), isTrue);
        }
      }
      expect(p.every((n) => n.at.isAfter(now)), isTrue);
    });

    test('nothing lands in quiet hours and nothing is sent when switched off', () {
      expect(plan(st: const ['22:30', '03:00', '07:59'], start: 'thrice', capture: 'off').isEmpty, isTrue);
      expect(plan(start: 'off', capture: 'off').isEmpty, isTrue);
    });

    test('frequency limits how many times are used', () {
      final once = plan(start: 'once', capture: 'off', days: 1);
      expect(once.length, 1);
      expect(once.first.at.hour, 9);
    });

    test('two reminders at nearly the same time collapse to one', () {
      final p = plan(st: const ['14:00'], ct: const ['14:10'], start: 'once', capture: 'once', days: 1);
      expect(p.length, 1);
    });

    test('bad times are ignored instead of crashing', () {
      expect(() => plan(st: const ['nope', '25:99', '9'], ct: const []), returnsNormally);
    });

    test('quiet hours span midnight', () {
      expect(insideQuietHours(DateTime(2026, 1, 1, 23, 0), '21:00', '08:00'), isTrue);
      expect(insideQuietHours(DateTime(2026, 1, 1, 7, 59), '21:00', '08:00'), isTrue);
      expect(insideQuietHours(DateTime(2026, 1, 1, 8, 0), '21:00', '08:00'), isFalse);
      expect(insideQuietHours(DateTime(2026, 1, 1, 12, 0), '21:00', '08:00'), isFalse);
    });

    test('the plan can be sent over the channel as plain data', () {
      final j = plan().first.toJson();
      expect(j['at'], isA<int>());
      expect(j['title'], isA<String>());
      expect(j['route'], startsWith('thoughtholder://'));
    });
  });

  group('XP and sharing', () {
    test('every game earns something, and nothing earns a huge amount', () {
      for (final id in gameInfo.keys) {
        expect(xpFor(id, 0), 10, reason: id);
        for (final score in [1, 10, 50, 500, 100000]) {
          expect(xpFor(id, score), inInclusiveRange(10, 55), reason: '$id $score');
        }
      }
      expect(xpFor('word_sprint', 10), greaterThan(xpFor('word_sprint', 2)));
    });

    test('share text carries the score, the level and the download link', () {
      final t = shareResultText('word_sprint', 9, 4, 'Starter');
      expect(t, contains('9'));
      expect(t, contains('Word Sprint'));
      expect(t, contains('Level 4 Starter'));
      expect(t, contains(appDownloadUrl));
      expect(appDownloadUrl, startsWith('https://'));
    });

    test('a scorecard lists only played games and works offline as plain text', () {
      final t = scorecardText(4, 'Starter', 620, {'quick_math': 24, 'odd_letter': 0, 'memory_6': 70});
      expect(t, contains('Quick Math: 24'));
      expect(t, contains('Memory Match (small): 70'));
      expect(t, isNot(contains('Odd Letter')));
      expect(t, contains('Level 4'));
      expect(t, contains(appDownloadUrl));
      expect(scorecardText(1, 'Starter', 0, {}), contains('No scores yet'));
    });
  });
}
