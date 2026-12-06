# Games, Levels and Guided Flows

How the brain games, levels, hearts and the guided "Make it doable" sheet work.
Source of truth is the code; this page says where to look.

## Hearts and coins
- Every mind game costs 1 heart (`EconomyConfig.heartCostToPlay`). Hearts are shared by all games and refill to 5 daily (cap 10, earned 1 per 5 ideas sorted).
- Out of hearts, the prompt in `lib/games/games_menu_screen.dart` (`_play`) offers: spend `EconomyConfig.heartCoinCost` (20) coins, sort to earn, or not now. Coins are one shared balance (`GamificationService.spendCoins`), so coins from any game count.
- Process Lab costs a heart. Task Sprint is free on purpose: the real work is the reward.
- Hearts come in halves (`SettingsService.grantHalfHearts`; two halves make a heart; `combineHalves` in `lib/services/thought_bonus.dart`).
- Ways to earn when there is nothing to sort: finish sorted tasks in Task Sprint (`earnSprintHalves`: half a heart for some done, a whole one for a cleared sprint, `EconomyConfig.sprintHalvesPerDay` halves a day), or add a real thought (`ThoughtProvider.claimThoughtOfTheDay`, called from text capture). The thought prize is once a day (5 coins and half a heart), only for a real sentence (`countsAsRealThought`: 3 words, 8 letters), and every 7th day in a row adds a whole heart and 20 coins (`planThoughtBonus`). It cannot be rushed because it is once a day; the streak is the nudge to come back. The out-of-hearts prompt checks for sortable thoughts and, with none, offers Task Sprint and Add a thought instead of Sort.

## Levels
- Per-game level lives in `SettingsService.gameLevel(id)` / `setGameLevel(id, level)` (stored as `game_level_<id>`; it only ever goes up).
- Quiz games (`lib/games/quiz_game_screen.dart`): a round clears at 7 in 10 right (Quick Math: `12 + 3*(level-1)` right in 60s). Clearing unlocks the next level; missing it replays the same level. Builders in `lib/games/brain_logic.dart` take `{int level = 1}`; level moves a window along an easy-to-hard ordered bank (`_pickForLevel`).
- Algorithm Quest (`lib/games/algorithm_logic.dart`): 8 hand-made levels, then `_generatedLevel(n)` makes a maze from the level number using breadth-first search, so every level is solvable (tested). `algorithmLevelCount` is 40.
- Task Sprint (`lib/games/task_sprint_screen.dart`): `sprintGoal(level)` tasks to pick (2 up to 6). All done = level up.
- Robot Missions (`lib/games/arena/`): program a vehicle on a grid. Pure logic is separate from screens so it is all tested.
  - `arena_engine.dart`: the simulator. Actions, parts (Gripper +0.5, Plow +0.8, Sensor +1.0, Turbo +2.0), conditions, limits (150 blocks, depth 6, 9000 loop turns, 1800 actions). Score = time + 0.6 x blocks + parts, lower is better.
  - `arena_campaign.dart`: 11 Training levels by hand, then 100 made-up levels in four districts of 25 (five stages of five; the number of jobs rises each stage). Built from the level number, so everyone sees the same level.
  - `arena_planner.dart`: proves each level can be solved and makes its reference ("par") program. A test checks all 111 levels.
  - `arena_lang.dart`: Python and Arduino C parsers. Typed text is never run; it becomes the same block tree, or an error with a line number and a suggestion.
  - Scores are stored on the device only (`SettingsService.arenaBest`). There is no online leaderboard.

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
