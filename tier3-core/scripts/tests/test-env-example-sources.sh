#!/usr/bin/env bash
# Every .env.example in the repo must source cleanly in bash (the deploy
# scripts load .env with `set -a; source`). An unquoted value with a space
# makes bash run the second word as a command and leaves the variable unset.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(cd "${here}/../../.." && pwd)"
fail=0

while IFS= read -r -d '' f; do
  err="$(env -i bash -c 'set -a; source "$1"' _ "${f}" 2>&1 >/dev/null || true)"
  if [[ -n "${err}" ]]; then
    echo "FAIL: ${f#"${root}/"}"; echo "${err}" | sed 's/^/  /'; fail=1
  else
    echo "PASS: ${f#"${root}/"}"
  fi
done < <(find "${root}" -name '.env.example' -not -path '*/.git/*' -print0)

exit "${fail}"
