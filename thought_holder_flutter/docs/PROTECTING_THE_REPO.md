# Protecting the repo from damaging changes

Layers, from your computer to GitHub. Each one stops a different mistake.

## 1. On your computer (already in the repo, turn on once)

    git config core.hooksPath tool/hooks

- `pre-commit`: blocks keys and secrets (`.jks`, `.keystore`, `key.properties`, `.env`, ...) and files over 5 MB.
- `pre-push`: blocks force-pushes to `main` and pushes where `flutter analyze` finds errors.

Bypass (rarely, and say why in the commit): `git commit --no-verify`.

## 2. On GitHub, automatic (already in the repo)

- `.github/workflows/ci.yml` runs analyze and the full test suite on every pull request and every push to `main`. It also fails if a key file is tracked.
- `.github/workflows/release.yml` refuses to build or publish unless the tag is well formed, matches `pubspec.yaml`, sits on `main`, and the tests pass.
- `.github/CODEOWNERS` lists the sensitive paths (workflows, update code, database, backup, Android, Windows) so they need the owner's review.
- `.github/pull_request_template.md` puts the safety checklist in every pull request.
- `test/repo_safety_test.dart` fails if someone weakens the release safeguards.

## 3. GitHub settings (you do these once; a file cannot)

These change how you can push, so they are yours to switch on. In the repo:
**Settings > Branches > Add branch protection rule**, branch `main`:

- [x] Require a pull request before merging (even from yourself; it gives you an undo point)
- [x] Require status checks to pass: select **Analyze and test**
- [x] Require review from Code Owners
- [x] Do not allow force pushes, do not allow deletions

**Settings > Tags > Protected tags**: pattern `v*`, so only admins can create or move release tags.

**Settings > Secrets**: signing secrets (`KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_PASSWORD`, `KEY_ALIAS`) are already secrets. Keep a private copy of the keystore: if it is lost, installed Android apps can never be updated.

With the GitHub CLI the same thing is:

    gh api -X PUT repos/Alberick45/Thoughtholder/branches/main/protection --input protection.json

Turn on **Dependabot alerts** under Settings > Code security if you want warnings about risky libraries.

## 4. Habits that matter more than any setting

- Work on a branch, open a pull request, let CI go green, then merge. `git revert` undoes any merged change.
- Anything touching data, sync, updates or the database ships as a beta first ([BETA_AND_RELEASES.md](BETA_AND_RELEASES.md)).
- Never commit `image.png`-style scratch files, installers, recordings or keys.
- Make a backup branch before a risky refactor: `git branch backup/before-x`.
- AI assistants follow `CONTRIBUTING.md` (it is binding); keep it short and current.

## If something bad got through

1. Do not force-push. Find the commit: `git log --oneline`.
2. `git revert <sha>` (keeps history, easy to review), push, ship the fix as a beta.
3. If a key leaked: rotate it first (new keystore/token), then clean up.
