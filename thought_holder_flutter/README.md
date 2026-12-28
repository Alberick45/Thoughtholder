# ThoughtHolder (local-first)

ThoughtHolder helps a busy or distracted mind turn a thought into a finished thing.

## Core loop
Capture -> Sort -> Make it doable -> Focus -> Done.

## What?s in this build
- **Capture**: quick text/voice capture (keeps capture instant).
- **Sort**: unsorted inbox with one-tap filing; ?Where can I do this?? tag (Laptop / Anywhere / Out) with a local rule suggestion.
- **Now**: pick what fits this moment (Anywhere/Out + 5/15/30/60 min) and mark done with one tap.
- **Make it doable**: turn an item into a clear next action (max 3 next actions, 2-minute first step), when/where, and an optional if-then cue.
- **Today / Do Next**: simple next-step picker (5?20m / Low energy / Waiting) with ?Why this??.
- **Weekly check-in**: gentle local 7-day summary (Settings > Weekly check-in).
- **Labs (off by default)**: optional experiments/games are hidden unless enabled in Settings > Labs.

## Privacy
- Local-first and private. No accounts, no telemetry, no ads.
- Your data stays on your device. Backups/exports are user-initiated.

## Dev
From `thought_holder_flutter/`:
- `flutter test`
- `dart analyze lib test`

## Developing safely
- To avoid touching your real AppData database during development, point the app at a throwaway folder:
  - PowerShell: `='C:\temp\th-dev-db'; flutter run -d windows`
  - The folder is created if missing; only that folder's 	houghts.db is used.
- Default behavior is unchanged when THOUGHTHOLDER_DB_DIR is not set.
- Before testing migrations on real data, work on a copy (never the original live DB).
