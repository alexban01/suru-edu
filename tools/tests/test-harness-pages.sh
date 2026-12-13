#!/usr/bin/env bash
#
# test-harness-pages.sh — tools/harness/pages-check.sh against a stand-in gh:
# a private repository gets a site only when the site itself is private.
# No network.
#
# Run: bash tools/tests/test-harness-pages.sh

set -euo pipefail
IFS=$'\n\t'

HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=lib/bash/test-harness.sh
source "${HERE}/../../lib/bash/test-harness.sh"
CHECK="${HERE}/../harness/pages-check.sh"

T="$(mktemp -d)"
trap 'rm -rf -- "$T"' EXIT
mkdir -p "${T}/bin"
# The stand-in answers "gh api repos/<r>" with FAKE_VIS and
# "gh api repos/<r>/pages" with FAKE_PAGES (a value, 404 or error).
cat > "${T}/bin/gh" <<'EOF'
#!/usr/bin/env bash
case "$2" in
  */pages)
    case "${FAKE_PAGES}" in
      404) echo "gh: Not Found (HTTP 404)" >&2; exit 1 ;;
      error) echo "gh: Server Error (HTTP 500)" >&2; exit 1 ;;
      *) printf '%s\n' "${FAKE_PAGES}" ;;
    esac ;;
  *)
    [[ "${FAKE_VIS}" != error ]] || { echo "gh: Bad credentials (HTTP 401)" >&2; exit 1; }
    printf '%s\n' "${FAKE_VIS}" ;;
esac
EOF
chmod 755 "${T}/bin/gh"

OUT="" RC=0
# check <visibility> <pages answer>: run the check, keep stdout and the exit code.
check() {
  RC=0
  OUT="$(PATH="${T}/bin:${PATH}" FAKE_VIS="$1" FAKE_PAGES="$2" GITHUB_OUTPUT="${T}/out" bash "$CHECK" owner/repo 2>/dev/null)" || RC=$?
}

echo "== public repository"
check public true;   assert_eq "public repo, public site: publish" "deploy=true" "$OUT"
check public 404;    assert_eq "public repo, Pages off: nothing" "deploy=false" "$OUT"

echo "== private and internal repositories"
check private true;  assert_eq "private repo, public site: nothing" "deploy=false" "$OUT"
check private false; assert_eq "private repo, private site: publish" "deploy=true" "$OUT"
check private null;  assert_eq "private repo, site visibility not stated: treated as public" "deploy=false" "$OUT"
check private 404;   assert_eq "private repo, Pages off: nothing" "deploy=false" "$OUT"
check internal true; assert_eq "internal repo, public site: nothing" "deploy=false" "$OUT"
check internal false; assert_eq "internal repo, private site: publish" "deploy=true" "$OUT"

echo "== no answer, no site"
check error true;    assert_eq "visibility unreadable: exit 1" 1 "$RC"
assert_eq "visibility unreadable: no deploy line" "" "$OUT"
check private error; assert_eq "Pages settings unreadable: exit 1" 1 "$RC"
check weird true;    assert_eq "unknown visibility: exit 1" 1 "$RC"

echo "== the answer reaches the workflow"
: > "${T}/out"
check private false
assert_eq "GITHUB_OUTPUT gets the answer" "deploy=true" "$(cat "${T}/out")"
RC=0; bash "$CHECK" 'not a repo' >/dev/null 2>&1 || RC=$?
assert_eq "a malformed repository name is a usage error" 2 "$RC"

test_summary
