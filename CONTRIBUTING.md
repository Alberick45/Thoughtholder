# Working on ThoughtHolder (people and AI assistants)

This app holds people's own ideas. Losing or corrupting them is the worst thing a change can do. Read this before editing. AI assistants: treat this file as binding.

## The five rules
1. **Do not break what exists.** Before changing a behaviour, find who uses it (`grep`) and what tests cover it. If you change a rule, update the tests and docs in the same change.
2. **Everything must be reversible.** Destructive actions (delete, move, rename, file, overwrite) go through an undo path (snackbar undo, trash, or a backup) like the existing ones. Database changes need a migration that takes a backup first (`database_migration_service.dart`). Never drop or rewrite user data silently.
3. **Small, committed steps.** One feature or fix per commit, with a message saying what changed for the user. You can always `git revert` a commit. Do not mix refactors with features. Never rewrite history of shared branches.
4. **Typed, explicit and flexible.** Dart is strongly typed: prefer typed models, enums, records and named parameters over loose `Map<String, dynamic>` and magic strings. Put rules in pure functions with no UI or storage (see `services/doable_guide.dart`, `games/brain_logic.dart`) so they can be tested. Keep numbers and costs in config (`economy_config.dart`) instead of burying them in screens. New parameters get defaults so old callers keep working.
5. **Prove it.** Run `dart analyze lib test` (no new errors or warnings) and the relevant `flutter test` files. Add tests for new logic. If you could not run something, say so; do not claim it works.

## Guard rails (read before touching these)
- Turn on the local hooks once: `git config core.hooksPath tool/hooks` (blocks keys, big files, force-pushes to main).
- Do not edit `.github/workflows/`, `tool/hooks/`, `.github/CODEOWNERS` or the update code (`lib/config/update_config.dart`, `lib/services/app_update_service.dart`) without the owner asking. `test/repo_safety_test.dart` fails if the release safeguards are weakened.
- Risky changes (data, sync, updates, database) ship as a beta tag (`v1.2.3-beta.1`) first. See `thought_holder_flutter/docs/BETA_AND_RELEASES.md` and `PROTECTING_THE_REPO.md`.

## Where things live
- Screens: `lib/*.dart`, `lib/games/`, `lib/widgets/`. Rules and services: `lib/services/`, `lib/utils/`, `*_logic.dart`.
- Docs: `thought_holder_flutter/docs/` (`HOW_IT_WORKS.md`, `DATA_MAP.md`, `GLOSSARY.md`, `GAMES_AND_GUIDED_FLOWS.md`).
- What's New: `RELEASE_NOTES.md`. Put new lines under a `## <version>` heading for the version you are shipping; the app shows only that section, and only lines starting with `- `. Write what is actually new, in plain words.

## Before you commit
- [ ] `dart analyze lib test` shows nothing new
- [ ] Relevant tests pass (`flutter test test/<file>.dart`); new logic has tests
- [ ] Anything destructive can be undone
- [ ] Docs and `RELEASE_NOTES.md` updated for user-visible changes
- [ ] No secrets, keys or personal data in code, logs or commits
- [ ] The change works for phone and desktop widths, and for users who are not technical: plain words, a hint where someone might not know what to do

## Helping people who are not technical
When a screen asks for something people may not understand (a measure, a goal, a bucket), explain it in one line, give examples they can tap, and never block them: every question can be skipped.

## Known gotchas
- Windows: the X button hides to the tray (`closeToTray`). `window_events.log` in the app data folder records why the window shows or hides.
- Disk space: Flutter builds and tests need free space. A full disk makes tests hang or fail to compile.
- Do not run two `flutter test` processes at once in this folder; they fight over the build cache.
