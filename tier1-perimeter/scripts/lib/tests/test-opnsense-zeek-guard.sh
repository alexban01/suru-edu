#!/usr/bin/env bash
# =============================================================================
# SURU Tier 1 — test-opnsense-zeek-guard.sh
# Runs the real OPNsense driver (_platform_deploy) with `ssh` and `scp` as PATH
# stubs, so a real run needs no network. The ssh stub logs every call and
# answers the zeekctl probe with ZEEK_PRESENT (0 = present, 1 = absent,
# 255 = ssh failure, with a message on stderr). Checks that a router without
# Zeek gets a WARN and no Zeek SCP/zeekctl, that one with Zeek still gets both,
# that a failed probe fails the deploy with ssh's message and is not reported
# as "Zeek not found", and that a dry run makes no SSH call.
# The revert on a failed probe is checked by extracting the shipped case block
# at run time and running it with a stubbed _opn_revert (_opn_revert is defined
# inside _platform_deploy, so it cannot be overridden from outside).
# Run: bash tier1-perimeter/scripts/lib/tests/test-opnsense-zeek-guard.sh
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../../../.." && pwd)"
DRIVER="${SCRIPT_DIR}/../../platforms/opnsense.sh"
# shellcheck source=../../../../lib/bash/test-harness.sh
source "${REPO_ROOT}/lib/bash/test-harness.sh"

WORK="$(mktemp -d)"
trap 'rm -rf -- "${WORK}"' EXIT
mkdir -p "${WORK}/bin"
cat > "${WORK}/bin/ssh" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "${!#}" >> "${SSH_LOG}"
case "${!#}" in
  "test -x /usr/local/bin/zeekctl")
    [[ "${ZEEK_PRESENT:-1}" == 255 ]] && echo "ssh: connect to host router.example.com port 22: Connection refused" >&2
    exit "${ZEEK_PRESENT:-1}" ;;
esac
exit 0
STUB
printf '#!/usr/bin/env bash\nexit 0\n' > "${WORK}/bin/scp"
chmod +x "${WORK}/bin/ssh" "${WORK}/bin/scp"
export PATH="${WORK}/bin:${PATH}" SSH_LOG="${WORK}/ssh.log"

export ROUTER_PLATFORM=opnsense ROUTER_HOST=router.example.com SURU_SKIP_BACKUP=true SURU_SKIP_XML_VERIFY=true
unset OPNSENSE_API_KEY || true

run_driver() { # ZEEK_PRESENT dry_run -> prints driver output, returns its rc
  : > "${SSH_LOG}"
  ( export ZEEK_PRESENT="$1"
    # shellcheck source=../../platforms/opnsense.sh
    source "${DRIVER}"
    _platform_deploy router.example.com "${WORK}/rendered" "$2" false ) 2>&1
}
has() { grep -q -- "$1" <<< "${out}"; }
expect() { # label yes|no pattern
  local got=no; has "$3" && got=yes
  if [[ "${got}" == "$2" ]]; then _pass "$1"; else _fail "$1"; fi
}

echo "== Zeek absent =="
rc=0; out="$(run_driver 1 false)" || rc=$?
assert_eq "absent: driver returns 0" 0 "${rc}"
expect "absent: WARN printed" yes 'WARN: Zeek not found'
expect "absent: no local.zeek SCP" no 'local.zeek'
expect "absent: no zeekctl deploy" no 'SSH: zeekctl deploy'

echo "== Zeek present =="
rc=0; out="$(run_driver 0 false)" || rc=$?
assert_eq "present: driver returns 0" 0 "${rc}"
expect "present: local.zeek SCP" yes 'SCP[^:]*: .*local.zeek'
expect "present: zeekctl deploy" yes 'SSH: zeekctl deploy'
expect "present: no WARN" no 'Zeek not found'

echo "== Probe fails (ssh rc 255), no backup tracked =="
rc=0; out="$(run_driver 255 false)" || rc=$?
assert_eq "probe fails: returns 1" 1 "${rc}"
expect "probe fails: named ERROR" yes 'ERROR: could not probe the router for Zeek (ssh rc=255)'
expect "probe fails: carries ssh's message" yes 'Connection refused'
expect "probe fails: not reported as absent" no 'Zeek not found'
expect "probe fails: no revert without a backup" no 'revert called but no backup'

echo "== Dry run makes no SSH call =="
rc=0; out="$(run_driver 0 true)" || rc=$?
assert_eq "dry-run: returns 0" 0 "${rc}"
expect "dry-run: says what it would probe" yes 'Would probe for /usr/local/bin/zeekctl'
assert_eq "dry-run: no ssh call" 0 "$(wc -l < "${SSH_LOG}" | tr -d ' ')"

echo "== Probe fails, backup tracked: revert exactly once =="
CASEBLK="$(awk '/^    case "\$\{_opn_zeek_rc\}" in/,/^    esac/' "${DRIVER}")"
if grep -q 'could not probe the router for Zeek' <<< "${CASEBLK}"; then _pass "case block extracted"; else _fail "case block extracted"; fi
run_case() { # revert_rc -> prints output, returns the block's rc
  # shellcheck disable=SC2034  # consumed by the extracted case block
  ( _opn_zeek=false _opn_zeek_rc=255 _opn_zeek_err="refused" _opn_backup_remote=/conf/backup/suru.xml.enc
    _revert_rc="$1"
    _opn_deploy_file() { :; }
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
expect "failing revert: CRITICAL surfaced" yes 'CRITICAL: revert after the Zeek probe failure'

test_summary
