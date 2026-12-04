# Games, Levels and Guided Flows

How the brain games, levels, hearts and the guided "Make it doable" sheet work.
Source of truth is the code; this page says where to look.

## Hearts and coins
- Every mind game costs 1 heart (`EconomyConfig.heartCostToPlay`). Hearts are shared by all games and refill to 5 daily (cap 10, earned 1 per 5 ideas sorted).
- Out of hearts, the prompt in `lib/games/games_menu_screen.dart` (`_play`) offers: spend `EconomyConfig.heartCoinCost` (20) coins, sort to earn, or not now. Coins are one shared balance (`GamificationService.spendCoins`), so coins from any game count.
- Process Lab costs a heart. Task Sprint is free on purpose: the real work is the reward.

## Levels
- Per-game level lives in `SettingsService.gameLevel(id)` / `setGameLevel(id, level)` (stored as `game_level_<id>`; it only ever goes up).
- Quiz games (`lib/games/quiz_game_screen.dart`): a round clears at 7 in 10 right (Quick Math: `12 + 3*(level-1)` right in 60s). Clearing unlocks the next level; missing it replays the same level. Builders in `lib/games/brain_logic.dart` take `{int level = 1}`; level moves a window along an easy-to-hard ordered bank (`_pickForLevel`).
- Algorithm Quest (`lib/games/algorithm_logic.dart`): 8 hand-made levels, then `_generatedLevel(n)` makes a maze from the level number using breadth-first search, so every level is solvable (tested). `algorithmLevelCount` is 40.
- Task Sprint (`lib/games/task_sprint_screen.dart`): `sprintGoal(level)` tasks to pick (2 up to 6). All done = level up.

## Process Lab
- Logic and the AI call: `lib/games/process_lab_logic.dart`. Screen: `lib/games/process_lab_screen.dart`.
- Blocks for a challenge come from `kitFor(title)`; "More blocks (AI)" adds more. Steps can have `choices` (cut diagonally, toast lightly).
- Typing is optional ("Type it instead"). With a Groq key it uses the AI; without one `localSteps` and `localEdit` work on the device.
- Previous / Next move between challenges and each challenge's work is kept in memory (`_drafts`).

## Make it doable (guided)
- Screen: `lib/widgets/make_doable_sheet.dart`. Wording and rules (pure, tested): `lib/services/doable_guide.dart`, tests in `test/doable_guide_test.dart`.
- Questions: kind of thing, first action, how will you know it is done (finish / number / percentage / something true / time), by when (date and time), how long, a reminder cue (habit, goal, reminder), small steps, where it lives.
- Filing: the sheet never files by itself. It calls back `fileTo`, `chooseBucket` and `suggestBuckets` given by `stream_screen.dart`, which reuse the existing undoable filing.
- The "When" label (Today / Soon / Later) is worked out from the due date (`whenLabelFor`), so people do not pick it.

## Pinned ideas
- `lib/widgets/pinned_stamp.dart` wraps idea cards. Pinned = grey wash plus a red PINNED stamp. Taps pass through.

## Windows window log
- `DesktopManager.logWindowEvent` writes `window_events.log` in the app data folder (last 200 lines). Closing with the X hides to the tray by default (`closeToTray`), so the app keeps running. If the window ever shows by itself, the line just before it names the cause.
