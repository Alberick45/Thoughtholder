# Where people can get lost (ADHD-first audit)

Goal: a person should never have to guess what a screen is for, where a button went,
or how to get back. This file records what we found, what we fixed, and what is still open.
Add to it whenever you add a screen.

## Principles
1. **Nothing moves.** A control must not appear, vanish or shift because of state. Reserve the space and grey it out.
2. **One question at a time**, in plain words, always skippable.
3. **Always a way out and a way to ask.** The ? button (or F1) is on every main screen. "Still lost? Go back to Today" is always in it.
4. **Undo beats confirm.** Prefer Undo after an action over a scary "are you sure".
5. **Say what happens next** on the button or the line under it.

## Found and fixed
| Where | Problem | Fix |
|---|---|---|
| Unsorted | No way back after Skip | Previous button, always visible, greyed when unavailable |
| Unsorted | "File in X" button and "N more waiting" line appeared/disappeared, shifting buttons (mis-taps) | Space is always reserved |
| Unsorted | Could not find a specific idea | Search by any word |
| Sort Game | No Previous; Previous would have shifted layout | Always-visible Previous; re-filing does not double count |
| Focus | Break it down gave a blank box: people did not know what a "tiny step" is | Question per step (first thing, then, last thing) and a hint when a step sounds like two steps or is long |
| Focus | No help when you cannot start | "I am stuck": pick why, get one next move (split it, 5-minute timer, add a getting-ready step) |
| Whole app | No obvious place to ask for help; Board had no top bar at all | ? button in the top bar, a floating one on the Board, F1 shortcut. It opens help for where you are, plus a search ("delete", "time", "pin") with Take me there |
| Make it doable | "Measure" confused people | Five plain choices with examples (see GAMES_AND_GUIDED_FLOWS.md) |

## Still open (candidates, not done)
- (Done already) Capture says "Saved to Unsorted" with Undo and takes you there.
- Library bucket detail: filters and search exist, but the meaning of each filter is not explained.
- Settings: long list; needs grouping and its own search.
- Backup/sync screens: technical words (BLE, pairing). Needs a plain "Which one do I need?" question first.
- (Done) Games menu now explains hearts and coins in one line on every visit.
- Onboarding is a one-off; the ? help is the replacement for returning users, so keep topics up to date.

## How to add help for a new feature
1. Add a `HelpTopic` to `lib/services/help_topics.dart` (title, summary in everyday words, 2 to 4 actions, search keywords).
2. If it has its own screen, add `IconButton(Icons.help_outline)` calling `HelpSheet.show(context, colors: c, topicId: '...')`.
3. Run `flutter test test/help_topics_test.dart`.

## Added later
- Make it doable and Focus recognise words (revise, call, buy, write, pay, tidy, gym, build, plan) and ask the matching question with tap-to-add steps (`lib/services/smart_questions.dart`). Add a topic there to teach it more.
- A quiet music note in Focus opens the person's own playlist link. Hold it to change the link. It is not shown anywhere else on purpose.
