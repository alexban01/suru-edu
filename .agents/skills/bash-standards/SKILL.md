---
name: bash-standards
description: Bash scripting standards — strict-mode header, quoting and option-terminator discipline, injection-safe argument handling, dependency checks, dry-run flags, temp-file and secret hygiene, traps, pipefail pitfalls, and shellcheck. Load when creating, editing or reviewing any .sh file, git hook or CI shell step.
---

# Bash standards

## Verify

```bash
bash -n path/to/script.sh
shellcheck --severity=warning path/to/script.sh   # clean; a warning is a bug
```

Every committed script is mode 755.

## Header

- `#!/usr/bin/env bash`, then a comment block: what it does, usage, exit codes.
- `set -euo pipefail` and `IFS=$'\n\t'`.
- `trap '<cleanup>' EXIT` when it creates temp files or partial state.
- Stay runnable on bash 3.2 (macOS) unless the project says otherwise: no
  `mapfile`, no associative arrays, no `${var,,}`.

## Quoting and injection safety

- Quote every expansion: `"$var"`, `"${arr[@]}"`, `"$(cmd)"`.
- End options before values: `rm -- "$file"`, `cp -- "$src" "$dst"`.
- No `eval` on anything that is not a literal.
- Argument lists are arrays, never a space-joined string.
- Do not parse `ls`; use globs or `find -print0 | while IFS= read -r -d ''`.
- `[[ ]]` for tests, `(( ))` for arithmetic; `n=$((n + 1))`, not `((n++))`,
  which returns non-zero when `n` is 0 and aborts under `set -e`.
- Quote heredoc delimiters (`<<'EOF'`) unless interpolation is intended.

## Pipelines under pipefail

- `producer | grep -q pattern` can report "no match" when it matched: `grep`
  exits at the first match, the producer dies writing, and pipefail returns its
  failure. Match a variable with a here-string (`grep -q pattern <<< "$var"`),
  or capture the output first.
- `[[:space:]]`, not `\s`, in `grep -E` and `sed`: BSD tools read `\s` as `s`.
- `cmd || true` on a step whose failure matters hides the failure. Handle it
  or let it fail (`docs/process/output-integrity.md`).

## Dependencies and flags

- Check tools first: `command -v jq >/dev/null || die "jq is required"`.
- A script that changes state supports `--dry-run`, and routes each
  destructive command through one wrapper that honours it.
- Validate inputs at the top; exit non-zero with a message that says what to do.
- Safe to run twice: check before creating, replace instead of appending.

## Secrets and temp files

- No secrets in the script, in arguments visible to `ps`, or in output; wrap
  sensitive sections in `set +x`.
- `mktemp` / `mktemp -d`, removed by the trap; `umask 077` for anything
  sensitive.

## Structure

- Functions for reused logic; `main "$@"` for anything non-trivial.
- Messages to stderr, data to stdout.
- A script with logic has a test beside it (`tests/test-<name>.sh`) that runs
  without network and cleans up after itself.
