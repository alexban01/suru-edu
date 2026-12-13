#!/usr/bin/env bash
#
# verify.local.sh — this repository's own checks, run by tools/harness/verify.sh
# as the "project" type, locally (make ci) and in the Harness CI job.
#
#   1. the Sigma contract: the raw-EVE deny-list and validate-sigma-rules.sh,
#      the same two steps as the Lint job in .github/workflows/ci.yml
#   2. every test script named tests/test-*.sh anywhere in the tree, so a new
#      test runs without being registered (tier 1 driver and lib tests, the
#      render pipeline, Logstash pipelines, the agent harness and its map)
#
# Tests need no network, firewall or SIEM. Everything runs; the exit status is
# 1 when anything failed, with the failing scripts listed.

set -euo pipefail
IFS=$'\n\t'

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
cd -- "${root}"
failed=()

if grep -rnE 'alert\.|suricata\.eve|qtype_name' tier2-telemetry/sigma/rules/; then
  printf 'verify.local: raw EVE / non-ECS field path in tier2-telemetry/sigma/rules/ (tier2-telemetry/sigma/README.md, "Deny-list")\n' >&2
  failed+=("sigma deny-list")
fi
bash tier2-telemetry/sigma/validate-sigma-rules.sh >/dev/null || failed+=("tier2-telemetry/sigma/validate-sigma-rules.sh")

while IFS= read -r t; do
  out="$(bash "$t" 2>&1)" || { printf '%s\n' "${out}" | tail -20 >&2; failed+=("$t"); }
done < <(git ls-files -co --exclude-standard | grep -E '(^|/)tests/test-[^/]*\.sh$' | sort)

if ((${#failed[@]})); then
  printf 'verify.local: FAILED: %s\n' "${failed[*]}" >&2
  exit 1
fi
printf 'verify.local: Sigma contract and every tests/test-*.sh passed\n'
