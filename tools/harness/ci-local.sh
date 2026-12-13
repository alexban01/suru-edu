#!/usr/bin/env bash
#
# ci-local.sh — every check before a push, from the same scripts the Harness
# CI job runs: the harness checks (tools/harness/check.sh), then verification
# by asset type (tools/harness/verify.sh), which ends with this repository's
# own checks and tests (tools/verify.local.sh).
#
# Usage: tools/harness/ci-local.sh [--changed <base-ref>] [--strict]
#   --changed <ref>  verify only the asset types among files that differ from
#                    the merge base with <ref>
#   --strict         a missing verifier tool fails the run
#
# The required checks on a pull request (Lint, Go test & vet, gosec, Scan) are
# in .github/workflows/ci.yml; docs/process/ci-and-gates.md maps each one to
# the command that reproduces it locally.

set -euo pipefail
IFS=$'\n\t'

here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
verify_args=()
while (($#)); do
  case "$1" in
    --changed) verify_args+=(--changed "${2:?--changed needs a ref}"); shift 2 ;;
    --strict) verify_args+=(--strict); shift ;;
    -h | --help) sed -n '3,16p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) printf 'ci-local: unknown argument: %s\n' "$1" >&2; exit 2 ;;
  esac
done

bash "${here}/check.sh"
# ${arr[@]+...}: an empty array is "unbound" under set -u on bash 3.2.
bash "${here}/verify.sh" ${verify_args[@]+"${verify_args[@]}"}
printf 'ci-local: passed. Say in the pull request which verifiers were SKIPPED (tool not installed).\n'
