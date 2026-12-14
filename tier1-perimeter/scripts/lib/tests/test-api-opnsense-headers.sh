#!/usr/bin/env bash
# =============================================================================
# SURU Tier 1 — test-api-opnsense-headers.sh
# Hermetic tests for the OPNsense side of scripts/lib/api.sh:
#   - a bodyless request sends no Content-Type (OPNsense answers 400 to a JSON
#     Content-Type with an empty body)
#   - a request with a body sends Content-Type: application/json
#   - api_health probes /api/ids/service/status (/core/system/info is a 404)
# `curl` is a PATH stub that records the header file and URL it is given.
# Run: bash tier1-perimeter/scripts/lib/tests/test-api-opnsense-headers.sh
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../../../.." && pwd)"
# shellcheck source=../../../../lib/bash/test-harness.sh
source "${REPO_ROOT}/lib/bash/test-harness.sh"

WORK="$(mktemp -d)"
trap 'rm -rf -- "${WORK}"' EXIT
mkdir -p "${WORK}/bin"

# Copies the --header @file (api.sh deletes it after curl returns) and logs
# the URL (last argument).
cat > "${WORK}/bin/curl" <<'STUB'
#!/usr/bin/env bash
prev=""
for a in "$@"; do
  [[ "${prev}" == "--header" && "${a}" == @* ]] && cp -- "${a#@}" "${API_TEST_WORK}/headers"
  prev="${a}"
done
printf '%s\n' "${!#}" > "${API_TEST_WORK}/url"
echo '{}'
STUB
chmod +x "${WORK}/bin/curl"
export API_TEST_WORK="${WORK}"
export PATH="${WORK}/bin:${PATH}"

export ROUTER_PLATFORM=opnsense ROUTER_HOST=router.test API_AUTH_MODE=api_key
export OPNSENSE_API_KEY=k OPNSENSE_API_SECRET=s
# shellcheck source=../api.sh
source "${SCRIPT_DIR}/../api.sh"
api_init

reset() { rm -f -- "${WORK}/headers" "${WORK}/url"; }
has_ct() { grep -qi '^Content-Type:' "${WORK}/headers"; }

echo "== bodyless GET =="
reset
api_request GET /ids/service/status > /dev/null
if has_ct; then _fail "GET: no Content-Type"; else _pass "GET: no Content-Type"; fi
if grep -q '^Authorization: Basic ' "${WORK}/headers"; then _pass "GET: Authorization sent"; else _fail "GET: Authorization sent"; fi

echo "== POST with body =="
reset
api_request POST /ids/service/reconfigure '{"a":1}' > /dev/null
if has_ct; then _pass "POST: Content-Type sent"; else _fail "POST: Content-Type sent"; fi

echo "== api_health =="
reset
api_health
assert_eq "api_health: probes ids/service/status" "https://router.test/api/ids/service/status" "$(cat "${WORK}/url")"

test_summary
