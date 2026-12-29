# ThoughtHolder (local-first)

ThoughtHolder helps a busy or distracted mind turn a thought into a finished thing.

## Core loop
Capture -> Sort -> Make it doable -> Focus -> Done.

## What's in this build
- **Capture**: quick text or voice capture.
- **Inbox**: one idea at a time, filed as Project, Everyday, Idea, Reference or Archive.
- **Add details**: optional tags, Where (Laptop / Anywhere / Out), how long and energy.
- **Browse**: everything sorted, with search, kinds and filters.
- **Today**: the next few tasks, with 5-20m, Low energy and Waiting filters.
- **Now**: what fits this moment, by place and minutes.
- **Make it doable**: a clear next action, up to three small steps, and an optional if-then line.
- **Weekly check-in**: a gentle local 7-day summary (Settings > Weekly check-in).
- **Labs (off by default)**: games and experiments.

## Privacy
- Local-first and private. No accounts, no telemetry, no ads.
- Your data stays on your device. Backups and exports happen only when you ask.

## Dev
From `thought_holder_flutter/`:
- `flutter test`
- `dart analyze lib test`

## Developing safely
- To keep your real database untouched while developing, point the app at a throwaway folder (PowerShell):
  `$env:THOUGHTHOLDER_DB_DIR='C:\temp\th-dev-db'; flutter run -d windows`
  Only that folder's `thoughts.db` is used. Settings are still shared with the installed app.
- Without the variable, behaviour is unchanged.
- Test migrations on a copy, never on the live database.
