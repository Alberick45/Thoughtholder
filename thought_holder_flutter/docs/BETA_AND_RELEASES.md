# Beta first, then everyone

Every change that touches data, sync, updates or the database goes to testers
before the public. Small wording or layout fixes can go straight to public.

## The two channels

| | Public | Beta |
|---|---|---|
| Tag | `v1.7.4` | `v1.7.4-beta.1` (then `-beta.2`, ...) |
| Who is offered it | everyone | only people who switched on **Settings > Updates & data safety > Get beta versions** |
| GitHub release | normal release (`latest`) | **pre-release** (never shown as "latest") |
| Manifest | `version.json` on the latest release | `version-beta.json` on the rolling `beta-channel` release |

A beta tester is always offered the **newer** of beta and public, so they never
get stuck behind everyone else.

## Shipping a beta

1. Finish the change on `main`. `flutter analyze lib test` and `flutter test` pass.
2. Bump `pubspec.yaml` to the **plain** version you are heading for, e.g. `1.7.4+27`
   (no `-beta` in pubspec).
3. In `RELEASE_NOTES.md`, add bullets under a `## 1.7.4` heading for this version (never under an old version). The app shows only that version's section.
4. Commit, push, then tag and push the tag:

       git tag -a v1.7.4-beta.1 -m "beta: <what to test>"
       git push origin v1.7.4-beta.1

5. GitHub Actions checks the tag, runs the tests, builds Android and Windows,
   publishes a pre-release and points `beta-channel` at it. Watch it under
   the repository's **Actions** tab.
6. Testers open **Check for updates** and get the beta.

## What testers do

Settings > Updates & data safety > **Tell the team how it feels**. They pick a
feeling (Loved it / Fine / Confusing / Broken), where it happened, and write a
line if they want. Nothing from their thoughts is attached; only that note,
the app version and the device type.

Feedback goes to the address in `BetaFeedbackConfig.feedbackEmail`
(`lib/services/beta_feedback.dart`). It is a private inbox (not a public GitHub
issue, which everyone could read). Note the address is in the source code, so it
is visible to anyone who reads the public repo. To change it, edit that one line
and ship a new beta. If it is ever empty, the app copies the note so the tester
can paste it wherever you ask.
Every note is also kept on the tester's phone (last 50), so a failed send loses nothing.

## Promoting a beta to everyone

When testers are happy and no serious "Broken" notes are open:

1. Make sure `main` still equals the tested beta, or re-test if code changed.
2. Tag the same version **without** `-beta`:

       git tag -a v1.7.4 -m "v1.7.4"
       git push origin v1.7.4

3. The pipeline builds again and publishes the public release. Everyone is offered it.

If the beta is bad: do nothing public. Fix on `main`, tag `v1.7.4-beta.2`.
Nobody outside the beta group ever saw it.

## Rolling back a public release

Public updates only move forward. To undo a bad release, fix forward: revert
the commit (`git revert <sha>`), bump the patch version, ship as beta, then public.
To stop a bad release being offered right now, edit the `version.json` asset on
the latest GitHub release (or mark that release as a draft); apps then see no update.

## Rules the pipeline enforces for you

- Tag must look like `v1.2.3` or `v1.2.3-beta.1`, otherwise nothing runs.
- The tag's version must equal `pubspec.yaml`'s version.
- The tagged commit must already be on `main`.
- Analyze (errors) and the full test suite must pass before anything is built.
- Beta tags never touch the public release or `version.json`.

These are also checked by `test/repo_safety_test.dart`, so weakening them fails a test.

## The release page (admin site)

`/admin/releases/` on the website (sign in through the footer "Admin login", then "Releases") lists every version
with its beta builds and the latest pipeline runs. **Make live** does exactly the manual step above: it creates
the public tag (`v1.7.4`) on the same commit as the newest beta, and the pipeline does the rest. It refuses a
version that has no beta, or is already live, and asks for the version and the admin password again.

Needs one more setting on the Vercel project that serves the site (never in the repo or in chat):
- `GITHUB_RELEASE_TOKEN`: a fine-grained personal access token for **only this repository**, with
  *Contents: read and write* and *Actions: read*. Without it the page still lists builds but Make live is off.

Code: `api/releases.js`, `api/promote.js`, rules in `api/_releases.js`, tests in `tool/release_api.test.js`.
A token that can create tags can publish to everyone, so keep it to this one repository and rotate it if it leaks.
