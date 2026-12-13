# Git workflow — fork, branch, pull request to main

The step-by-step guide for a person is `HOW-TO-CONTRIBUTE.md`; the rules a
pull request is held to are in `CONTRIBUTING.md`. This file is what an agent
needs on top of them.

## The flow

```
cybrd0ne/suru-edu main  (protected; squash merge only)
        ▲  pull request, CI green, code owner review
        │
<your fork>  fix/<name>, feature/<name>, docs/<name>
        ▲  branched from an up-to-date main
```

- Nobody, person or agent, pushes to `main`, on the project or on a fork. A
  push to a fork's `main` makes every later pull request from that fork carry
  it.
- One problem per branch and per pull request (`CONTRIBUTING.md`, "Ground
  rules"). A second problem found on the way is an issue, not a second commit.
- Keep the branch current by merging or rebasing on `upstream/main` before the
  pull request; resolve conflicts by reading both sides.
- An agent opens a pull request only when the person asks, and never merges,
  approves or closes one.

Set up a fork clone once:

```bash
git remote add upstream https://github.com/cybrd0ne/suru-edu.git
git fetch upstream
make install-hooks
```

## Commits

- Conventional commits: `feat:`, `fix:`, `docs:`, `refactor:`, `test:`,
  `chore:`, `security:`, `perf:`, `build:`, `ci:`, with the tier as scope
  where one applies (`fix(tier1): ...`). A change to an API, schema, index or
  container interface has `!` after the type or `BREAKING CHANGE:` in its
  body.
- Every commit is signed off: `git commit -s` (Developer Certificate of
  Origin). The commit hook refuses a commit without it.
- The message says what changed and why, for a reader with no access to the
  session (`neutral-authoring.md`).
- No secrets, keys, tokens, `.env` files, firewall backups or real addresses,
  ever. The repository is public and its history permanent.

## Before a push

1. `make ci` on the tree you will push (`ci-and-gates.md`).
2. Commit all of it, signed off.
3. For a non-trivial change, round 0 of `review-response.md`: `make review`.
4. Push the branch to the fork and open the pull request against
   `cybrd0ne/suru-edu` `main` with the template filled, Evidence and
   AI assistance included (`ai-assistance.md`).

Never rewrite history that a pull request already shows, and never bypass a
check (`--no-verify`, a disabled step). When a push would need a bypass, stop
and ask.

## Enforcement

| Where | What | Covers |
|---|---|---|
| `tools/harness/guard.sh` through the tool's hooks | Refuses an agent's direct push to a protected branch; reading or editing secret material (`tools/harness/env-check.sh` says whether a key is set, never its value); a live-looking key in a write or a command; a deletion outside the project | Tools with hooks |
| `.githooks/pre-push` (`make install-hooks`) | No direct push to `main`; release tag names | Every tool and person on that clone |
| `.githooks/commit-msg` | Conventional subject; DCO sign-off | Same |
| CI (`ci-and-gates.md`) | Lint, Go test & vet, gosec, Scan; Harness | Every pull request |
| Branch protection on the host | Pull request only, code owner review, resolved conversations, squash merge, signed history on `main`, fork workflows approved by a maintainer | Everyone |

The host's protection is the control; the hooks tell the author first.
