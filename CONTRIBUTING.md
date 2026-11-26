# Contributing to Vehicle -_- RTS Control

Thank you for helping improve the mod!

## Target Branch & Version
- Target **Factorio 2.1** API exclusively.
- Open all Pull Requests against the **`develop`** branch (not `main`).

## Guidelines
- Keep changes focused on the bug or feature described in your PR.
- Do not bump the `"version"` field in `info.json` or manually edit release blocks in `changelog.txt` - release packaging and changelogs are managed automatically during release staging.
- Test your changes in Factorio 2.1 (and verify Lua syntax) before submitting.
- Please explain what changed and how to reproduce/test it in your PR description.

## Release Workflow Note
Accepted PRs are merged into `develop`, tested together with upcoming changes in our local staging pipeline, and published back to `main` on the next release.
