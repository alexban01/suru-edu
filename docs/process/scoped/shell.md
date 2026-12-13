---
description: Shell scripts and git hooks — strict mode, quoting, portability, verification.
globs: "**/*.sh, .githooks/*"
---

- Header: `#!/usr/bin/env bash`, a comment saying what the script does and how to call it, `set -euo pipefail`.
- Quote every expansion; end options with `--` before a value; argument lists are arrays; no `eval` on data.
- Runs on bash 3.2 (macOS) and GNU or BSD tools: no `mapfile`, no associative arrays, `[[:space:]]` not `\s`.
- Under pipefail, never `producer | grep -q`: match a variable with a here-string.
- A script that changes state supports `--dry-run`, validates its input first, and is safe to run twice.
- No secrets in the script, its arguments or its output. Temp files from `mktemp`, removed by a trap.
- Mode 755. A script with logic has a test that runs without network: `tests/test-<name>.sh` beside it, sourcing `lib/bash/test-harness.sh`.
- A script that talks to a firewall reuses `tier1-perimeter/scripts/lib/` (ssh, api, safety timer, secrets) and keeps `--dry-run` and `--verbose`; it never echoes a password, key or token, even with `--verbose`.
- Verify: `bash -n <file>` and `shellcheck --severity=warning <file>`; then `make verify`.
- Full standard: the `bash-standards` skill.
