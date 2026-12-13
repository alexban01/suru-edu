#!/usr/bin/env bash
#
# check.sh — the harness's own checks, the same locally (make check) and in CI.
# Each failure says what to do about it.
#
#   1. AGENTS.md exists and stays within its line budget; CLAUDE.md only
#      imports it and no other per-tool instruction file exists
#   2. every rule in docs/process/ is indexed in AGENTS.md, and every repository
#      path AGENTS.md or a rule names exists
#   3. skill and role adapters match their source      (tools/harness/sync.sh --check)
#   4. hook configuration parses and the guard is executable
#   5. no invisible or bidirectional-control characters in tracked files
#
# Budget: HARNESS_AGENTS_MAX_LINES (200).

set -euo pipefail
IFS=$'\n\t'

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
max_agents="${HARNESS_AGENTS_MAX_LINES:-200}"
bad=0
problem() { printf 'harness: FAIL %s\n' "$*" >&2; bad=1; }
step() { printf '== harness: %s\n' "$*"; }

step "AGENTS.md budget"
if [[ ! -f "${root}/AGENTS.md" ]]; then
  problem "AGENTS.md is missing: it is the one source every agent tool reads"
else
  lines="$(wc -l < "${root}/AGENTS.md" | tr -d ' ')"
  ((lines <= max_agents)) || problem "AGENTS.md has ${lines} lines, over ${max_agents}: move detail into docs/process/ or a skill and keep a one-line pointer"
fi

step "tool pointer files carry no rules of their own"
# Anything said to one tool only would be missing for the others.
if [[ -f "${root}/CLAUDE.md" ]]; then
  extra="$(awk '
    /<!--/ { c = 1 }
    !c && $0 !~ /^[[:space:]]*$/ && $0 != "@AGENTS.md" { print }
    /-->/ { c = 0 }' "${root}/CLAUDE.md" | head -3)"
  grep -qx '@AGENTS.md' "${root}/CLAUDE.md" \
    || problem "CLAUDE.md does not import AGENTS.md: its first line must be @AGENTS.md"
  [[ -z "${extra}" ]] \
    || problem "CLAUDE.md has content of its own (\"$(head -1 <<< "${extra}" | cut -c1-60)\"): move it to AGENTS.md so every tool gets it; CLAUDE.md only imports"
fi
for f in "${root}/.github/copilot-instructions.md" "${root}/GEMINI.md"; do
  [[ ! -f "$f" ]] || problem "${f#"${root}/"} exists: every tool reads AGENTS.md; move its content there and delete it"
done

step "rules indexed, named paths exist"
if [[ -d "${root}/docs/process" && -f "${root}/AGENTS.md" ]]; then
  for rule in "${root}"/docs/process/*.md; do
    [[ -f "$rule" ]] || continue
    rel="docs/process/$(basename -- "$rule")"
    grep -qF -- "${rel}" "${root}/AGENTS.md" \
      || problem "${rel} is not indexed in AGENTS.md (\"Read before you act\"): a rule no agent is sent to is never read"
  done
fi
# A path in backticks that starts with a harness directory and has no
# placeholder or wildcard must exist.
tools="claude copilot antigravity"
if [[ -f "${root}/tools/harness/tools.conf" ]]; then
  tools="$(grep -vE '^[[:space:]]*(#|$)' "${root}/tools/harness/tools.conf" | tr ',\n' '  ' || true)"
fi
off_tool() {
  local t=""
  case "$1" in
    .claude/*) t="claude" ;;
    .github/agents* | .github/hooks* | .github/instructions*) t="copilot" ;;
    .agents/rules* | .agents/hooks.json) t="antigravity" ;;
    *) return 1 ;;
  esac
  case " ${tools} " in *" ${t} "*) return 1 ;; esac
  return 0
}
while IFS= read -r doc; do
  [[ -f "$doc" ]] || continue
  while IFS= read -r ref; do
    off_tool "${ref}" && continue
    [[ -e "${root}/${ref}" ]] || problem "${doc#"${root}/"} names ${ref}, which does not exist: fix the path or remove the sentence"
  done < <(grep -oE '`(docs|tools|\.agents|\.githooks|\.claude|\.github)/[A-Za-z0-9._/-]+`' "$doc" | tr -d '`' | sort -u)
done < <(printf '%s\n' "${root}/AGENTS.md"; find "${root}/docs/process" "${root}/.agents/roles" "${root}/.agents/skills" -type f -name '*.md' 2>/dev/null | sort)

step "skill and role adapters"
bash "${root}/tools/harness/sync.sh" --check || bad=1

step "hook configuration"
for f in .claude/settings.json .github/hooks/harness.json .agents/hooks.json; do
  [[ -f "${root}/${f}" ]] || continue
  jq empty "${root}/${f}" 2>/dev/null || problem "${f} is not valid JSON"
  grep -q 'tools/harness/guard.sh' "${root}/${f}" || problem "${f} does not run tools/harness/guard.sh"
done
[[ -x "${root}/tools/harness/guard.sh" ]] || problem "tools/harness/guard.sh is not executable (chmod 755)"

step "no invisible or bidirectional-control characters"
if git -C "${root}" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  while IFS= read -r -d '' f; do
    [[ -f "${root}/${f}" ]] || continue
    grep -Iq . "${root}/${f}" 2>/dev/null || continue   # binary or empty
    grep -q 'HARNESS-GUARDRAIL-ALLOW-UNICODE:[[:space:]]*[^[:space:]]' "${root}/${f}" && continue
    perl -CSD -ne 'if (/[\x{00AD}\x{061C}\x{180E}\x{200B}-\x{200F}\x{202A}-\x{202E}\x{2060}-\x{2069}\x{FEFF}\x{E0000}-\x{E007F}]/) { $bad = 1 } END { exit($bad ? 1 : 0) }' "${root}/${f}" 2>/dev/null \
      || problem "${f} contains invisible or bidirectional-control characters: remove them (docs/process/output-integrity.md)"
  done < <(git -C "${root}" ls-files -z)
fi

[[ "$bad" -eq 0 ]] || { printf 'harness: checks failed\n' >&2; exit 1; }
printf 'harness: all checks passed\n'
