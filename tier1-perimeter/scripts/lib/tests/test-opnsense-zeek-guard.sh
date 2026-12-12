#!/usr/bin/env bash
# =============================================================================
# SURU Tier 1 — test-opnsense-zeek-guard.sh
# Runs the real OPNsense driver (_platform_deploy) in dry-run with `ssh` and
# `scp` as PATH stubs. The ssh stub answers the zeekctl probe with
# ZEEK_PRESENT (0 = present, 1 = absent, 255 = ssh failure). Checks that a
# router without Zeek gets a WARN and no Zeek SCP/zeekctl, that one with Zeek
# still gets both, and that a failed probe is not reported as "Zeek not found".
# Run: bash tier1-perimeter/scripts/lib/tests/test-opnsense-zeek-guard.sh
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../../../.." && pwd)"
# shellcheck source=../../../../lib/bash/test-harness.sh
source "${REPO_ROOT}/lib/bash/test-harness.sh"

WORK="$(mktemp -d)"
trap 'rm -rf -- "${WORK}"' EXIT
mkdir -p "${WORK}/bin"
cat > "${WORK}/bin/ssh" <<'STUB'
#!/usr/bin/env bash
case "${!#}" in *zeekctl*) exit "${ZEEK_PRESENT:-1}" ;; esac
exit 0
STUB
printf '#!/usr/bin/env bash\nexit 0\n' > "${WORK}/bin/scp"
chmod +x "${WORK}/bin/ssh" "${WORK}/bin/scp"
export PATH="${WORK}/bin:${PATH}"

export ROUTER_PLATFORM=opnsense ROUTER_HOST=router.test SURU_SKIP_BACKUP=true
unset OPNSENSE_API_KEY || true

run_driver() { # ZEEK_PRESENT -> prints driver output, returns its rc
  ( export ZEEK_PRESENT="$1"
    # shellcheck source=../../platforms/opnsense.sh
    source "${SCRIPT_DIR}/../../platforms/opnsense.sh"
    _platform_deploy router.test "${WORK}/rendered" true false ) 2>&1
}

echo "== Zeek absent =="
rc=0; out="$(run_driver 1)" || rc=$?
assert_eq "absent: driver returns 0" 0 "${rc}"
if grep -q 'WARN: Zeek not found' <<< "${out}"; then _pass "absent: WARN printed"; else _fail "absent: WARN printed"; fi
if grep -q 'local.zeek' <<< "${out}"; then _fail "absent: no local.zeek SCP"; else _pass "absent: no local.zeek SCP"; fi
if grep -q 'SSH: zeekctl deploy' <<< "${out}"; then _fail "absent: no zeekctl deploy"; else _pass "absent: no zeekctl deploy"; fi

echo "== Zeek present =="
rc=0; out="$(run_driver 0)" || rc=$?
assert_eq "present: driver returns 0" 0 "${rc}"
if grep -q 'SCP: .*local.zeek' <<< "${out}"; then _pass "present: local.zeek SCP"; else _fail "present: local.zeek SCP"; fi
if grep -q 'SSH: zeekctl deploy' <<< "${out}"; then _pass "present: zeekctl deploy"; else _fail "present: zeekctl deploy"; fi
if grep -q 'Zeek not found' <<< "${out}"; then _fail "present: no WARN"; else _pass "present: no WARN"; fi

echo "== Probe fails (ssh rc 255), dry-run =="
rc=0; out="$(run_driver 255)" || rc=$?
assert_eq "probe fails: dry-run returns 0" 0 "${rc}"
if grep -q 'could not probe the router for Zeek (ssh rc=255)' <<< "${out}"; then _pass "probe fails: named WARN"; else _fail "probe fails: named WARN"; fi
if grep -q 'Zeek not found' <<< "${out}"; then _fail "probe fails: not reported as absent"; else _pass "probe fails: not reported as absent"; fi
if grep -q 'local.zeek\|SSH: zeekctl deploy' <<< "${out}"; then _fail "probe fails: no Zeek stage"; else _pass "probe fails: no Zeek stage"; fi

test_summary
