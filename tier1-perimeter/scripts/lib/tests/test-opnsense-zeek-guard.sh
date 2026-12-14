#!/usr/bin/env bash
# =============================================================================
# SURU Tier 1 — test-opnsense-zeek-guard.sh
# Runs the real OPNsense driver (_platform_deploy) in dry-run with `ssh` and
# `scp` as PATH stubs. The ssh stub answers the zeekctl probe with
# ZEEK_PRESENT (0 = present, 1 = absent, 255 = ssh failure). Checks that a
# router without Zeek gets a WARN and no Zeek SCP/zeekctl, that one with Zeek
# still gets both, and that a failed probe is not reported as "Zeek not found".
# A failed probe in a real run must fail the deploy and revert exactly once;
# that branch is checked by extracting the shipped case block at run time and
# running it with a stubbed _opn_revert (_opn_revert is defined inside
# _platform_deploy, so it cannot be overridden from outside).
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

run_driver() { # ZEEK_PRESENT [dry_run] -> prints driver output, returns its rc
  ( export ZEEK_PRESENT="$1"
    # shellcheck source=../../platforms/opnsense.sh
    source "${SCRIPT_DIR}/../../platforms/opnsense.sh"
    _platform_deploy router.test "${WORK}/rendered" "${2:-true}" false ) 2>&1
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

echo "== Probe fails (ssh rc 255), real run, no backup tracked =="
rc=0; out="$(run_driver 255 false)" || rc=$?
assert_eq "probe fails: real run returns 1" 1 "${rc}"
if grep -q 'ERROR: could not probe the router for Zeek (ssh rc=255)' <<< "${out}"; then _pass "probe fails: named ERROR"; else _fail "probe fails: named ERROR"; fi
if grep -q 'Zeek not found' <<< "${out}"; then _fail "probe fails: real run not reported as absent"; else _pass "probe fails: real run not reported as absent"; fi
if grep -q 'revert called but no backup' <<< "${out}"; then _fail "probe fails: no revert without a backup"; else _pass "probe fails: no revert without a backup"; fi

echo "== Probe fails, real run, backup tracked: revert exactly once =="
CASEBLK="$(awk '/^  case "\$\{_opn_zeek_rc\}" in/,/^  esac/' "${SCRIPT_DIR}/../../platforms/opnsense.sh")"
if [[ -n "${CASEBLK}" ]]; then _pass "case block extracted"; else _fail "case block extracted"; fi
run_case() { # revert_rc -> prints output, returns the block's rc
  # shellcheck disable=SC2034  # consumed by the extracted case block
  ( dry_run=false _opn_zeek=false _opn_zeek_rc=255 _opn_backup_remote=/conf/backup/suru.xml.enc
    _opn_deploy_file() { :; }
    _revert_rc="$1"
    _opn_revert() { echo revert >> "${WORK}/revert.marker"; return "${_revert_rc}"; }
    _block() { eval "${CASEBLK}"; }
    _block ) 2>&1
}
rm -f -- "${WORK}/revert.marker"
rc=0; out="$(run_case 0)" || rc=$?
assert_eq "backup: returns 1" 1 "${rc}"
assert_eq "backup: reverted once" 1 "$(wc -l < "${WORK}/revert.marker" | tr -d ' ')"
rm -f -- "${WORK}/revert.marker"
rc=0; out="$(run_case 1)" || rc=$?
assert_eq "failing revert: still returns 1" 1 "${rc}"
if grep -q 'CRITICAL: revert after the Zeek probe failure' <<< "${out}"; then _pass "failing revert: CRITICAL surfaced"; else _fail "failing revert: CRITICAL surfaced"; fi

test_summary
