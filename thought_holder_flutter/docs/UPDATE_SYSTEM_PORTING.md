# Adding ThoughtHolder's update system to another Flutter app

Goal: in-app "Update available" with notes, download, checksum check, one-tap
install (Android APK, Windows installer), beta channel and beta feedback.
Follow the steps in order. Budget: about half a day if the app already ships
from GitHub Releases and signs its Android builds.

You copy files, then change **six values**. Everything else is generic.

## Files to copy

| From ThoughtHolder | What it does | Change |
|---|---|---|
| `lib/config/update_config.dart` | repo owner/name, manifest URLs, manifest model | owner, repo name |
| `lib/services/app_update_service.dart` | check, compare versions, download, verify SHA-256, install | MethodChannel name; imports of settings/recording/logger |
| `lib/widgets/update_sheets.dart` | "Update available" sheet, progress, errors | colors/fonts; the backup call (see below) |
| `lib/settings/updates_group.dart` | "Check for updates" + beta switch screen | trim to what you need |
| `lib/services/beta_feedback.dart` | pure feedback model, mail link, store | `feedbackEmail`, `subjectPrefix`, app name |
| `lib/widgets/beta_feedback_sheet.dart` | tester feedback sheet | colors |
| `assets/updater/update_helper.ps1` | Windows: waits for the app to close, runs installer, reopens | app exe name |
| `tool/generate_version_json.py` | builds `version.json` with checksums from `RELEASE_NOTES.md` | app/file names |
| `.github/workflows/release.yml`, `ci.yml` | tagged build and publish, safety checks | names, secrets, paths |
| `tool/hooks/`, `.github/CODEOWNERS`, PR template | repo protection | owner name |
| `windows/installer/*.iss` | Inno Setup installer | new AppId, names |
| `test/update_*`, `beta_feedback_test.dart`, `repo_safety_test.dart` | proves it still works | package name |

## The six values to change

1. `UpdateConfig.repoOwner` / `repoName` (GitHub repo that hosts releases; **must be public**, or downloads need a token).
2. MethodChannel name `com.thoughtholder.app/updater` in the Dart service **and** in `MainActivity.kt` (same string both sides).
3. Android `applicationId` in the FileProvider authority (`${applicationId}.fileprovider` already adapts).
4. Installer: new `AppId` GUID in the `.iss` file (never reuse ThoughtHolder's), app name, exe name; update `update_helper.ps1` exe name.
5. `BetaFeedbackConfig.feedbackEmail` and app name text.
6. Release asset names in `generate_version_json.py` and the workflow (`thoughtholder-*` to `yourapp-*`).

## Steps

### 1. Dart dependencies (pubspec)
`http`, `crypto`, `package_info_plus`, `path_provider`, `path`, `url_launcher`, `provider`. Add `assets/updater/update_helper.ps1` under `flutter: assets:`.

### 2. Android native
- Manifest: `<uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES" />` and `INTERNET`.
- Manifest: the `FileProvider` block (`${applicationId}.fileprovider`, resource `@xml/filepaths`); copy `res/xml/filepaths.xml`.
- `MainActivity.kt`: copy the updater `MethodChannel` handler with four methods: `getAppVersion`, `canRequestPackageInstalls`, `openInstallPermissionSettings`, `installApk`.

### 3. Windows
- Copy the `.iss`, set new `AppId`, keep `CloseApplications=yes`, `RestartApplications=yes`, `PrivilegesRequired=lowest` (no admin prompt for updates).
- Copy `update_helper.ps1` and its asset entry.

### 4. Wire it into the app
- At startup (after the first frame): `AppUpdateService.instance.checkForUpdates(settings: settings)`, then `isUpdateAvailable`, then show `UpdateAvailableSheet`.
- A "Check for updates" row in settings calling the same with `manual: true`.
- The service expects a settings object with: `betaUpdatesEnabled`, `lastUpdateCheckTime`, `skippedVersion`, `skippedBuild`, and a Hive `box` for pending-update markers. Copy those getters/setters from `settings_service.dart` (search for `beta_updates_enabled`, `skipped_update_build`, `last_update_check`).
- Replace the pre-install backup call with your own app's data backup, or delete it if the app holds no user data. Keep a backup step if it does.

### 5. Publishing (the part that trips people up)
- **Signing**: create one Android keystore, keep a private copy, and store `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_PASSWORD`, `KEY_ALIAS` as GitHub secrets. Every update must be signed with the same key or Android refuses it.
- **Version numbers**: the workflow takes the version from the tag and sets the build number to `100 + run_number`, so it always goes up. Pubspec's version must match the tag's base.
- **Manifest** (`version.json`): `version`, `build`, `minSupportedBuild`, `notes`, and per platform `url` + `sha256`. The app refuses a download whose checksum differs.
- Public manifest URL: `releases/latest/download/version.json`. Beta manifest URL: `releases/download/beta-channel/version-beta.json` (a rolling pre-release, because `latest` ignores pre-releases).
- Tags: `vX.Y.Z` public, `vX.Y.Z-beta.N` beta. See [BETA_AND_RELEASES.md](BETA_AND_RELEASES.md).

### 6. Prove it (do this before telling anyone it works)
1. Install build **A** (e.g. 0.0.1) on a phone and a PC.
2. Tag `v0.0.2-beta.1`, wait for the pipeline, turn on beta in the app, check for updates: it must offer 0.0.2, download, verify and install.
3. Tag `v0.0.2`: a non-beta install must now be offered it; the beta install must not be offered anything older.
4. Break the checksum on purpose (edit `version.json`): the app must refuse. Put it back.
5. Turn the network off mid-download: the app must show an error and keep working.

## Mistakes that cost time

- Different signing key on a later build: Android says "app not installed". Never change it.
- Private repo: the manifest URL returns 404 to the app. Use a public releases repo.
- Version in the tag does not match pubspec: the new pipeline stops on purpose. Fix pubspec.
- Windows `flutter build --build-name` must be plain digits (`1.7.4`, not `1.7.4-beta.1`); the workflow already strips the suffix.
- `RELEASE_NOTES.md` only shows lines starting with `- `.
- Forgetting `REQUEST_INSTALL_PACKAGES` or the FileProvider: the download works, the install button does nothing.
- Windows: if PowerShell is launched `detached`, it exits without running the script. Use `ProcessStartMode.normal` (already done in the service).
