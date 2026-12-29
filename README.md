# Thoughtholder

> **Set down any thought, anywhere. Then turn it into something done.**  
> A zero-friction, local-first thought holder for **Android** and **Windows Desktop**: capture by voice or text from the app, the widget or a hotkey, then sort it, break it into small steps and finish it.

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter)](https://flutter.dev)
[![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20Windows-blue)](https://github.com/Alberick45/Thoughtholder)
[![Architecture](https://img.shields.io/badge/Architecture-Local--First%20%7C%20SQLite-003B57?logo=sqlite)](https://sqlite.org)
[![Privacy](https://img.shields.io/badge/Privacy-100%25%20Offline%20%26%20Private-success)](#-privacy--local-first)
[![License](https://img.shields.io/badge/Version-1.7.7-gold)](#-downloads--installation)

---

## 💡 The Problem: Ideas Don’t Wait

Great ideas strike at the most inconvenient times: while walking, mid-lecture, during workouts, or right before falling asleep.

Traditional note-taking apps fail because they require too much friction:
- **Focus Disruption**: Unlocking the phone, navigating folder hierarchies, and picking tags forces your brain out of creative flow.
- **“I’ll remember it later” syndrome**: You won't. Crucial details vanish within minutes if not held immediately.
- **Scattered Chaos**: Notes end up fragmented across messaging apps, paper scraps, screenshots, and fleeting memories.
- **Cloud Lag**: Cloud-based apps spin or stutter when network connectivity is slow or unavailable.

**Thoughtholder eliminates this friction completely.** Capture now, organize when you're ready.

---

## 🎯 The Core Loop (what the app is for)

Thoughtholder helps people whose minds are busy turn a thought into a finished thing, without getting stuck on the way.
Product people call this the app's **core loop** (the main feature is its **core value**, and the goal it serves is the **north star**).
Ours is:

**Capture → Sort → Make it doable → Focus → Done**

| Step | What happens | Where |
|---|---|---|
| Capture | Get it out of your head in one tap (voice or text) | Capture tab, `Ctrl+Shift+B` |
| Sort | One idea at a time, five buttons: Project, Everyday, Idea, Reference, Archive | Library > Inbox |
| Make it doable | Plain questions turn it into a first step, a finish line and a date | Idea menu, Next up card |
| Focus | One task, one small step. "I am stuck" helps you start | Today > Focus |
| Done | Finish and repeat | Today |

**Everything you see must serve that loop.** Brain games are an optional extra, hidden unless you switch them on in
Settings > Labs. Backup and sync keep the ideas safe. The **?** help button (or `F1`) is on every screen so nobody stays
lost. The feature-by-feature check is in [`thought_holder_flutter/docs/CORE_LOOP.md`](thought_holder_flutter/docs/CORE_LOOP.md);
where people get confused: [`thought_holder_flutter/docs/CONFUSION_AUDIT.md`](thought_holder_flutter/docs/CONFUSION_AUDIT.md).

---

## ⚡ What Thoughtholder Does

Thoughtholder gives you an instant, always-ready capture pad across both your mobile device and your desktop workspace.

### 🎙️ 1-Tap Brain Dump (Voice & Text)
- **Zero-Wait Recording**: Open the app or tap the widget and speak immediately.
- **Screen-Off Background Recording**: Put your phone down and keep talking; recording continues uninterrupted even when the screen locks.
- **Quick Voice/Text Switch**: Instantly toggle between audio voice notes and fast typing.

### 🖥️ Desktop Command Center (Windows)
- **Global Summon Hotkey**: Press `Ctrl + Shift + B` from any application or game to summon the Brain Dump window immediately.
- **System Tray Background Daemon**: Runs quietly in the Windows notification tray without cluttering your taskbar.
- **Single-Instance Window Control**: Never opens accidental duplicate windows—re-launching focuses and restores the active window.

### 📥 Library: Board, Inbox and Browse
- **Inbox**: new thoughts wait here, shown one at a time. File each with one tap, skip, or go back.
- **Add details** (all optional): tags, where you can do it, how long it takes and how much energy it needs.
- **Browse**: everything sorted, with search, kinds and filters. On a wide window, details and filters open at the side.
- **Automatic Smart Titles**: clear headers so you never stare at blank notes.
- **Today and Now**: a short list of what to do next, or what fits the minutes you have.

Contributing (people and AI): [`CONTRIBUTING.md`](CONTRIBUTING.md). Optional games and guided planning: [`GAMES_AND_GUIDED_FLOWS.md`](thought_holder_flutter/docs/GAMES_AND_GUIDED_FLOWS.md).

### 🔒 Privacy & Local-First Freedom
- **No Account Required**: No logins, no telemetry, no tracking, and no ads.
- **Offline SQLite Engine**: All ideas and buckets are stored locally on your device in standard SQLite.
- **Encrypted Bundles (`.thoughtbundle`)**: Export or import your entire notebook with authenticated **AES-256-GCM** encryption and **Argon2id** key derivation.
- **Local Pairing & Sync**: Direct device-to-device synchronization (BLE QuickLink & QR pairing) without passing through central cloud servers.

---

## 🏗️ Project Architecture & Structure

The repository is built as a unified cross-platform Flutter application backed by native platform runners for Windows and Android:

```text
thoughtholder/
├── thought_holder_flutter/          # Core Flutter application
│   ├── lib/
│   │   ├── main.dart                # App bootstrap & multi-platform initialization
│   │   ├── capture_screen.dart      # Voice/Text Brain Dump with screen-off audio capture
│   │   ├── library/                 # Library: Inbox, Browse, details and filter panels
│   │   ├── stream_screen.dart       # Board, Trash and the older bucket views
│   │   ├── idea_detail_screen.dart  # Idea viewer, editor, and bucket selector
│   │   ├── desktop_manager.dart     # Windows tray daemon, global hotkey (Ctrl+Shift+B), window manager
│   │   ├── database_helper.dart     # SQLite schema, migrations, and automatic undo snapshots
│   │   ├── thought_provider.dart    # Reactive state management and ranking engine
│   │   ├── services/
│   │   │   ├── thought_bundle_service.dart  # Encrypted .thoughtbundle export & safe import
│   │   │   ├── backup_service.dart          # Automatic pre-import database backups
│   │   │   ├── ble_sync_service.dart        # Peer-to-peer QuickLink BLE sync protocol
│   │   │   └── pairing_service.dart         # X25519 key exchange, SAS & QR pairing
│   │   ├── widgets/
│   │   │   ├── keyboard_safe_sheet.dart     # Keyboard-aware bottom sheets
│   │   │   └── swipe_tabs.dart              # Gesture-driven page switching
│   │   └── settings/                        # User preferences, theme, gestures, and audio settings
│   │
│   ├── windows/                     # Native Windows C++ Runner (Win32 window, tray, mutex, manifest)
│   ├── android/                     # Native Android runner (audio foreground service, permissions)
│   └── test/                        # Comprehensive unit and widget tests (126+ test suite)
│
└── website/                         # Web landing page and download showcase (index.html, assets)
```

---

## 📥 Downloads & Installation

Thoughtholder is available as an Android APK and a Windows native desktop application.

### 📱 Android Installation

1. **Download the APK**: get the `.apk` from the [latest release](https://github.com/Alberick45/Thoughtholder/releases/latest).
2. **Install**:
   - Open the downloaded `.apk` file on your phone.
   - If Android prompts you, tap **Settings** and allow *Install unknown apps* for your browser or file manager.
   - If Google Play Protect shows a notice, tap **More details** → **Install anyway** *(standard for direct APK installs outside the Play Store)*.
3. **Permissions**:
   - Open Thoughtholder and grant **Microphone** permission when prompted for voice capture.

---

### 💻 Windows Desktop Installation

1. **Download the installer**: get `thoughtholder-setup-<version>.exe` from the [latest release](https://github.com/Alberick45/Thoughtholder/releases/latest) and run it.
2. **Launch & Shortcut Options**:
   - **Desktop Shortcut**: Launch via the **Thoughtholder** icon on your Desktop.
   - **Start Menu**: Search for `ThoughtHolder` in your Windows Start Menu.
   - **Run Dialog**: Press <kbd>Win</kbd> + <kbd>R</kbd>, type `ThoughtHolder`, and press <kbd>Enter</kbd>.
   - **Global Hotkey**: Press <kbd>Ctrl</kbd> + <kbd>Shift</kbd> + <kbd>B</kbd> from anywhere in Windows to trigger instant capture.

#### Local Installation Path
If already installed via the setup script, the program bundle lives at:
```text
C:\Users\<User>\AppData\Local\Programs\ThoughtHolder\thought_holder_flutter.exe
```

---

## 🛠️ Building from Source

To compile Thoughtholder yourself from source:

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (>= 3.11.0)
- **For Android**: Android Studio & Android SDK (API 34+)
- **For Windows**: Visual Studio 2022 with the *"Desktop development with C++"* workload

### Build Steps

1. **Clone the repository**:
   ```bash
   git clone https://github.com/Alberick45/Thoughtholder.git
   cd Thoughtholder/thought_holder_flutter
   ```

2. **Install dependencies**:
   ```bash
   flutter pub get
   ```

3. **Run the test suite**:
   ```bash
   flutter test
   ```

4. **Build Android Release APK**:
   ```bash
   flutter build apk --release
   # Output: build/app/outputs/flutter-apk/app-release.apk
   ```

5. **Build Windows Desktop Executable**:
   ```bash
   flutter build windows --release
   # Output: build/windows/x64/runner/Release/thought_holder_flutter.exe
   ```

---

## 🛡️ Security & Integrity

- **VirusTotal Scan**: You can upload any build or APK directly to [VirusTotal](https://www.virustotal.com) for independent third-party multi-engine verification.
- **SHA-256 Fingerprint**: Verified against release bundles to prevent tampering or corruption during transit.

---

## 📄 License & Attribution

Built with passion by **A3PK Labs** · *Build. Break. Learn. Repeat.*
