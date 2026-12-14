#!/usr/bin/env bash
# =============================================================================
# SURU Tier 1 — test-opnsense-staged-install.sh
# Runs the real OPNsense driver (_platform_deploy) with `ssh` and `scp` as PATH
# stubs that log every call. Checks that every file the driver installs into a
# root-owned path (local.zeek, the syslog-ng drop-in) is copied by scp into the
# staging directory only and then installed with `cp` on the router: through
# sudo for a non-root deploy account, without it for root. A dry run makes no
# scp or ssh call.
# Run: bash tier1-perimeter/scripts/lib/tests/test-opnsense-staged-install.sh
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
# Each stub logs its last argument: the remote command for ssh, the
# destination (user@host:path) for scp.
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "${!#}" >> "${SSH_LOG}"\nexit 0\n' > "${WORK}/bin/ssh"
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "${!#}" >> "${SCP_LOG}"\nexit 0\n' > "${WORK}/bin/scp"
chmod +x "${WORK}/bin/ssh" "${WORK}/bin/scp"
export PATH="${WORK}/bin:${PATH}" SSH_LOG="${WORK}/ssh.log" SCP_LOG="${WORK}/scp.log"

export ROUTER_PLATFORM=opnsense ROUTER_HOST=router.example.com SURU_SKIP_BACKUP=true SURU_SKIP_XML_VERIFY=true
unset OPNSENSE_API_KEY SSH_MUX_OPTS || true

run_driver() { # ssh_user dry_run -> prints driver output, returns its rc
  : > "${SSH_LOG}"; : > "${SCP_LOG}"
  ( export ROUTER_SSH_USER="$1"
    # shellcheck source=../../platforms/opnsense.sh
    source "${DRIVER}"
    _platform_deploy router.example.com "${WORK}/rendered" "$2" false ) 2>&1
}
logged() { grep -qxF -- "$2" "$1"; }
expect_logged() { # label yes|no log line
  local got=no; logged "$3" "$4" && got=yes
  if [[ "${got}" == "$2" ]]; then _pass "$1"; else _fail "$1 (expected ${2}: $4)"; fi
}

STAGE=/tmp/suru-staging
SNG=/usr/local/etc/syslog-ng.conf.d/suru.conf
ZEEK=/usr/local/share/zeek/site/local.zeek

for user in deploy-user root; do
  echo "== ROUTER_SSH_USER=${user} =="
  sudo=""; [[ "${user}" != root ]] && sudo="sudo "
  rc=0; out="$(run_driver "${user}" false)" || rc=$?
  assert_eq "${user}: driver returns 0" 0 "${rc}"
  outside="$(grep -v "^${user}@router.example.com:${STAGE}/" "${SCP_LOG}" || true)"
  assert_eq "${user}: every scp lands in ${STAGE}" "" "${outside}"
  expect_logged "${user}: syslog-ng drop-in staged" yes "${SCP_LOG}" "${user}@router.example.com:${STAGE}/suru.conf"
  expect_logged "${user}: syslog-ng drop-in installed" yes "${SSH_LOG}" "${sudo}cp '${STAGE}/suru.conf' '${SNG}'"
  expect_logged "${user}: local.zeek staged" yes "${SCP_LOG}" "${user}@router.example.com:${STAGE}/local.zeek"
  expect_logged "${user}: local.zeek installed" yes "${SSH_LOG}" "${sudo}cp '${STAGE}/local.zeek' '${ZEEK}'"
  expect_logged "${user}: staged drop-in removed" yes "${SSH_LOG}" "rm -f '${STAGE}/suru.conf'"
done

echo "== Dry run copies nothing =="
rc=0; out="$(run_driver deploy-user true)" || rc=$?
assert_eq "dry-run: returns 0" 0 "${rc}"
assert_eq "dry-run: no scp call" 0 "$(wc -l < "${SCP_LOG}" | tr -d ' ')"
assert_eq "dry-run: no ssh call" 0 "$(wc -l < "${SSH_LOG}" | tr -d ' ')"
if grep -q "Install: ${STAGE}/suru.conf -> ${SNG}" <<< "${out}"; then
  _pass "dry-run: says what it would install"
else
  _fail "dry-run: says what it would install"
fi

test_summary
