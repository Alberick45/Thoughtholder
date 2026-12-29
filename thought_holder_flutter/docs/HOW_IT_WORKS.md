# How ThoughtHolder Works

A plain-language guide to how ThoughtHolder organizes your ideas, where your information lives, and what happens step by step when you use the app.

---

## 1. Map of the App

The main tabs are Today, Capture and Library, with Settings from the menu.

- **Library** (`lib/library/library_home.dart`): Board, Inbox and Browse, with Trash under the menu.
  - **Inbox** (`inbox_screen.dart`): new ideas one at a time, five kind buttons.
  - **Browse** (`browse_screen.dart`): everything sorted, with search, kinds and filters.
  - `details_panel.dart` and `side_panel.dart`: one Details panel, a bottom sheet on a phone and a side panel on a wide window.
- **Capture** (`lib/capture_screen.dart`): record or type a thought.
- **Board, Trash and old bucket views** (`lib/stream_screen.dart`).
- **History** (`lib/history_screen.dart`): finished ideas.
- **Duplicate Finder** (`lib/duplicate_finder_screen.dart`).
- **Settings** (`lib/settings_modal.dart` and `lib/settings/`). Labs brings back games and the old Library.

---

## 2. Where Your Data Lives

ThoughtHolder keeps your data locally on your computer or phone so it works completely offline:

| Kind of Data | Where It Is Stored | Exact File Path |
| :--- | :--- | :--- |
| **Ideas & Buckets** | Local SQLite Database | `AppData\Roaming\ThoughtHolder\ThoughtHolder\databases\thoughts.db` (Windows)<br>`databases/thoughts.db` (Android) |
| **Preferences & Settings** | Hive Key-Value Box | `AppData\Roaming\com.example\ThoughtHolder\thought_holder_settings.hive` |
| **Secret Pairing Keys** | OS Secure Storage (Credential Vault) | Windows Credential Manager / Android KeyStore |
| **Voice Recordings** | Temporary Audio Files | Temporary cache directory (e.g. `recording_temp.wav`), deleted once transcribed |
| **Cloud Backups (Optional)** | Google Drive App Data | Hidden private folder on Google Drive (`thought_holder_backup.json`) |

---

## 3. What Happens Step-by-Step

### (a) When You Type an Idea
1. You type your thought into the text box on the Capture screen and tap Save.
2. The app assigns the idea a globally unique identifier (UUID v4) and auto-generates a clean title.
3. The idea is saved to the SQLite database with `status = 'active'`, `done = 0`, and `bucket = null`.
4. A pleasant save sound plays, and your new thought lands at the top of your **Inbox**.

### (b) When You Record a Voice Idea
1. You tap the Record button. The microphone starts listening, and the app mutes interface sounds so they don't get recorded.
2. While you speak, audio is written to a temporary WAV file on your device.
3. When you tap Stop, the app sends the audio to the Groq Whisper AI service (if configured) or your device's built-in speech recognition to turn voice into written text.
4. If transcription succeeds, the audio is converted to a text idea and saved to the **Inbox**. The temporary sound file is deleted.
5. If you have no internet or Groq is unreachable, the audio file is preserved safely so it can be transcribed later without losing what you said.

### (c) When You Sort an Idea
1. In the Inbox, you tap Project, Everyday, Idea, Reference or Archive. "Add details" is optional.
2. The app files the idea in that kind's "Unfiled" bucket and records the time of the change.
3. The idea leaves the Inbox and appears in Browse.
4. "Note moved to ..." appears with **Undo**.

### (d) When You Mark an Idea Done
1. You tap "Mark done" on an idea card.
2. The app updates `done = 1`, `status = 'completed'`, and records `done_at` with the current time.
3. The idea leaves your active queue and moves to **History**.
4. A completion tone plays, and an Undo notification gives you 5 seconds to put it back immediately.

### (e) When You Trash and Restore an Idea
1. You open the `⋯` menu on an idea card and tap "Move to Trash".
2. The app sets `trashed = 1` and `status = 'vaulted_trash'`. It disappears from your active lists.
3. To restore it, tap the 3D trash button in the bottom right corner, find the thought, and tap "Restore". It returns exactly where it was before.
4. If you tap "Delete forever", the thought is permanently removed, and a tombstone (a record that it was deleted) is saved so other devices don't accidentally bring it back during sync.

### (f) When You Back Up and Restore
1. **Backup**: SQLite's `VACUUM INTO` creates an exact, frozen copy of `thoughts.db` even while the app is running.
2. **Restore**: Replacing the live database file with a verified backup restores all thoughts, buckets, and history exactly as they were at that snapshot.

### (g) When You Sync Between Two Devices
1. Two nearby devices connect directly over Bluetooth Low Energy (BLE) without needing the internet.
2. They compare timestamps (Hybrid Logical Clocks) to see what changed on each side since the last sync.
3. Newer edits win automatically. If an idea was edited on both devices while disconnected, a conflict copy is preserved in Unsorted so you never lose either version.

## Repeating tasks
- A task comes back undone only when its Repeats setting is Daily or Weekly (`lib/utils/repeat_rule.dart`, used by `ThoughtProvider.checkAndResetRecurrence`, the edit dialog and the Today rows). Nothing stored means it does not repeat. This used to be daily for every Main and Sides task.

## Today shows five tasks
- `planToday` (`lib/utils/today_plan.dart`, limit `todayFocusLimit` = 5) splits the open Main tasks into the first five and the rest. Pinned ("Start here") goes first. The rest sit under a folded "Also on Main" row on `today_screen.dart`. Nothing is removed from Main.

## Plan my day
- `lib/services/plan_matcher.dart` (pure, local, no AI): `matchPlan` compares each line you write with your open ideas by shared words (filler and plural endings dropped; Same at 0.75, Related at 0.34). One idea is never given to two lines. Screen: `lib/widgets/plan_day_sheet.dart`. Choosing puts matches on Main (`fileThought`), saves unmatched lines as new Main ideas, makes the first line "Start here", then `offerTidyUp` can move the other non-repeating Main tasks to Later using the normal snooze and its Undo.

## New Library

On by default; switch it off in Settings > Labs. Code is in `lib/library/`. Old buckets are kept in the data but not listed; re-sort them from the Library menu.

- Every bucket has one kind: project, everyday, idea, reference or archive.
- Optional tags (personal, work, school, revisit) are `#name` entries in `thoughts.tags`; see `lib/library/thought_tags.dart`.
- Inbox files an idea into that kind's "Unfiled" bucket. Browse lists sorted ideas; Archive shows only when chosen.
- The kinds do not yet change what Today or Now show.

## Sync: which change wins

For an idea edited on both devices, the newer copy wins as a whole (text clashes also keep a "Conflict copy"). It is not merged field by field.

## What a .thoughtbundle holds

Ideas, buckets, tags, Where, pins, steps, dates and bucket kinds. Not voice audio, settings or keys. Import adds missing ideas; it does not re-apply sorting to ideas that are still there with the same text.
