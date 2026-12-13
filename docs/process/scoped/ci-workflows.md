---
description: CI workflows and actions — pinning, permissions, untrusted input.
globs: ".github/workflows/**, .github/actions/**, .github/dependabot.yml"
---

- Changing CI is an ask-first change: it decides what every later change must pass.
- Pin every action to a full commit SHA with the version in a comment (`tools/harness/check-action-pins.sh` enforces it).
- `permissions:` at the top is `contents: read`; a job widens only what it needs.
- Text from a pull request (title, body, branch name, commit message, file names) is untrusted: pass it through `env:`, never interpolate `${{ ... }}` into a `run:` script.
- `pull_request_target` never checks out and runs the pull request code. A job with secrets or write permission runs only code from the base branch.
- A job has `timeout-minutes`. A check that is required must not be skippable by the change it judges.
- The workflow calls a script in the repository that also runs locally (`make ci`), so the two cannot drift.
- Never weaken, skip or delete a check to make a change pass.
- Verify: `tools/harness/check-action-pins.sh` and `actionlint`; then `make verify`.
