# Safety hooks

Turn them on once per clone:

    git config core.hooksPath tool/hooks

- `pre-commit` blocks key/secret files and files over 5 MB.
- `pre-push` blocks force-pushes to main and pushes that fail `flutter analyze`.

Hooks run on your computer only. The server-side guard is `.github/workflows/ci.yml`
plus branch protection (docs/PROTECTING_THE_REPO.md).
