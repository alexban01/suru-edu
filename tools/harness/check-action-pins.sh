#!/usr/bin/env bash
#
# check-action-pins.sh — every action a workflow uses is pinned to a full
# commit SHA. A tag or a branch can be moved to other code after review; a
# commit cannot. Local actions (./path) and images pinned by digest pass.
#
# Usage: tools/harness/check-action-pins.sh [<dir>]   (default: the repository root)
# Reads .github/workflows/*.yml|yaml and .github/actions/*/action.yml|yaml.
# Exit 0 when every `uses:` is pinned, 1 otherwise.

set -euo pipefail
IFS=$'\n\t'

root="${1:-$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)}"
bad=0 seen=0

while IFS= read -r file; do
  [[ -f "${file}" ]] || continue
  n=0
  while IFS= read -r line; do
    n=$((n + 1))
    [[ "${line}" =~ ^[[:space:]]*(-[[:space:]]+)?uses:[[:space:]]*([^[:space:]#]+) ]] || continue
    ref="${BASH_REMATCH[2]}"
    ref="${ref%\"}"; ref="${ref#\"}"; ref="${ref%\'}"; ref="${ref#\'}"
    seen=$((seen + 1))
    case "${ref}" in
      ./*) continue ;;
      docker://*@sha256:*) continue ;;
    esac
    if [[ ! "${ref}" =~ @[0-9a-f]{40}$ ]]; then
      printf 'action-pins: %s:%d uses %s — pin it to a full commit SHA and keep the version in a comment (uses: owner/action@<40 hex>  # vX.Y.Z)\n' \
        "${file#"${root}/"}" "${n}" "${ref}" >&2
      bad=1
    fi
  done < "${file}"
done < <(find "${root}/.github/workflows" "${root}/.github/actions" -type f \( -name '*.yml' -o -name '*.yaml' \) 2>/dev/null | sort)

[[ "${bad}" -eq 0 ]] || exit 1
printf 'action-pins: %d action reference(s), all pinned\n' "${seen}"
