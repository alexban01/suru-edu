#!/usr/bin/env bash
# Runs a copy of generate-frontdoor-cert.sh in a temp repo tree with a
# throwaway root CA, then checks the key ownership contract:
#   - key mode is 0600
#   - as root: key is owned by 101:101 (nginx uid in the proxy container)
#   - not root: the script warns with the chown command to run
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
src="${here}/../generate-frontdoor-cert.sh"
command -v openssl >/dev/null 2>&1 || { echo "SKIP: openssl not found"; exit 0; }

tmp="$(mktemp -d)"
trap 'rm -rf "${tmp}"' EXIT
scripts="${tmp}/tier4-operations/frontdoor/proxy/scripts"
ca="${tmp}/tier4-operations/pki/certs"
mkdir -p "${scripts}" "${ca}"
cp "${src}" "${scripts}/"
openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj "/CN=test-ca" \
  -keyout "${ca}/root-ca-key.pem" -out "${ca}/root-ca.pem" 2>/dev/null

err="$(bash "${scripts}/generate-frontdoor-cert.sh" 2>&1 >/dev/null)"
key="${tmp}/tier4-operations/frontdoor/proxy/certs/frontdoor-key.pem"

[[ "$(stat -c %a "${key}")" == 600 ]] || { echo "FAIL: key mode is not 600"; exit 1; }
if [[ ${EUID} -eq 0 ]]; then
  [[ "$(stat -c %u:%g "${key}")" == 101:101 ]] || { echo "FAIL: key not owned by 101:101"; exit 1; }
  echo "PASS: key 0600 owned by 101:101"
else
  [[ "${err}" == *"sudo chown 101:101"* ]] || { echo "FAIL: no chown warning: ${err}"; exit 1; }
  echo "PASS: key 0600, non-root warning printed"
fi
