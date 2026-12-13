#!/usr/bin/env bash
#
# test-harness-map.sh — docs/harness-map.html stays true to the agent harness.
# Fails when a harness file has no part in the map, when a part names a file
# that does not exist, when a pending part has landed but is not marked in use,
# or when a view names a part that is not defined. No network.
#
# Run: bash tools/tests/test-harness-map.sh

set -euo pipefail
IFS=$'\n\t'

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
map="${root}/docs/harness-map.html"
fail=0
problem() { printf '  [FAIL] %s\n' "$*" >&2; fail=1; }

[[ -f "$map" ]] || { echo "missing: docs/harness-map.html" >&2; exit 1; }
data="$(perl -0ne 'print $1 if m{<script type="application/json" id="map-data">(.*?)</script>}s' "$map")"
[[ -n "$data" ]] || { echo "harness-map: no map-data block" >&2; exit 1; }
jq empty <<< "$data" 2>/dev/null || { echo "harness-map: map-data is not valid JSON" >&2; exit 1; }

# Every part's file exists, unless it is proposed or pending; a pending part
# whose file now exists must be marked in use.
while IFS=$'\t' read -r id status path; do
  [[ -n "$path" ]] || continue
  if [[ "$status" == "proposed" || "$status" == "pending" ]]; then
    [[ ! -e "${root}/${path}" ]] || problem "${id}: ${path} exists now; mark it \"ok\""
  else
    [[ -e "${root}/${path}" ]] || problem "${id}: ${path} does not exist"
  fi
done < <(jq -r '.nodes[] | [.id, .status, (.path // "")] | @tsv' <<< "$data")

# Every harness file of these kinds has a part whose path is that file.
paths="$(jq -r '.nodes[].path // empty' <<< "$data")"
want() { grep -qxF -- "$1" <<< "$paths" || problem "no part in the map for $1"; }
while IFS= read -r f; do
  want "${f#"${root}/"}"
done < <(
  find "${root}/.agents/skills" -mindepth 2 -maxdepth 2 -name SKILL.md
  find "${root}/.agents/roles" "${root}/docs/process" "${root}/docs/process/scoped" -maxdepth 1 -name '*.md'
  find "${root}/tools/harness" -maxdepth 1 -name '*.sh'
  find "${root}/.githooks" "${root}/.github/workflows" -maxdepth 1 -type f
)

# Views name only defined parts, and every part appears in a view.
undefined="$(jq -r '[.nodes[].id] as $ids | .views[] | .id as $v | .stages[].n[] | select(. as $n | $ids | index($n) | not) | "\($v): \(.)"' <<< "$data")"
while IFS= read -r x; do [[ -z "$x" ]] || problem "view names an undefined part: ${x}"; done <<< "$undefined"
unused="$(jq -r '[.views[].stages[].n[]] as $used | .nodes[].id | select(. as $i | $used | index($i) | not)' <<< "$data")"
while IFS= read -r x; do [[ -z "$x" ]] || problem "part in no view: ${x}"; done <<< "$unused"

[[ "$fail" -eq 0 ]] || exit 1
echo "test-harness-map: $(jq '.nodes | length' <<< "$data") parts, $(jq '.views | length' <<< "$data") views, all files present"
