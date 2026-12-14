#!/usr/bin/env bash
# Runs the PORTS template from deploy.sh cmd_status against a throwaway
# container that exposes one port without publishing it (null binding, as
# OpenSearch does for 9200) and publishes another. The template must exit 0
# and list only the published port. Skips when docker is unavailable.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
deploy="${here}/../deploy.sh"
image="busybox:1.37.0"
name="suru-test-status-ports-$$"

if ! docker info >/dev/null 2>&1; then
  echo "SKIP: docker not available"; exit 0
fi
if ! docker image inspect "${image}" >/dev/null 2>&1 \
   && ! docker pull -q "${image}" >/dev/null 2>&1; then
  echo "SKIP: ${image} not present and cannot be pulled (offline?)"; exit 0
fi

fmt="$(grep -o "{{range \$p,\$c := .NetworkSettings.Ports}}[^']*" "${deploy}")"
[[ -n "${fmt}" ]] || { echo "FAIL: PORTS template not found in deploy.sh"; exit 1; }

trap 'docker rm -f "${name}" >/dev/null 2>&1 || true' EXIT
docker run -d --rm --name "${name}" --expose 9200 -p 127.0.0.1::80 \
  "${image}" sleep 60 >/dev/null

out="$(docker inspect --format="${fmt}" -- "${name}")" \
  || { echo "FAIL: template errored on an unpublished port"; exit 1; }

[[ "${out}" == *"80/tcp->"* ]] || { echo "FAIL: published port missing: '${out}'"; exit 1; }
[[ "${out}" != *"9200"* ]]     || { echo "FAIL: unpublished port listed: '${out}'"; exit 1; }
echo "PASS: ${out}"
