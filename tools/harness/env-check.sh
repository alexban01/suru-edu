#!/usr/bin/env bash
#
# env-check.sh — say whether configuration keys are set, never their values.
# The guard refuses commands that read an environment file; this is the way to
# learn which keys a session can rely on without the values entering it.
#
# For each key it reports the process environment and the two files dotenv
# tools read at the repository root, .env and .env.local:
#   API_URL      environment:missing  .env:set  .env.local:empty
# A value is "empty" when nothing, or only a pair of quotes, follows the "=".
#
# Usage: tools/harness/env-check.sh KEY [KEY...]
# Exit:  0 every key is set somewhere, 1 a key is missing or empty everywhere,
#        64 usage.
#
# Test: bash tools/tests/test-harness-guard.sh

set -euo pipefail
IFS=$'\n\t'

usage() { printf 'usage: %s KEY [KEY...]\n' "${0##*/}" >&2; exit 64; }
[[ $# -gt 0 ]] || usage
for key in "$@"; do
  [[ "$key" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || { printf 'env-check: not a key name: %s\n' "$key" >&2; usage; }
done

root="$(git rev-parse --show-toplevel 2>/dev/null || pwd -P)"

# file_state <file> <key>: set | empty | missing, from the last assignment.
# Only the length of the value is looked at; it is never printed.
file_state() {
  local file="$1" key="$2"
  [[ -f "$file" ]] || { echo missing; return; }
  perl -ne '
    BEGIN { $k = shift @ARGV; $s = "missing" }
    next unless /^\s*(?:export\s+)?\Q$k\E\s*=\s*(.*?)\s*$/;
    my $v = $1; $v =~ s/(?:^|\s+)#.*$// unless $v =~ /^["\x27]/;
    $s = ($v eq "" || $v eq "\"\"" || $v eq "\x27\x27") ? "empty" : "set";
    END { print "$s\n" }
  ' "$key" "$file"
}

rc=0
width=0
for key in "$@"; do [[ ${#key} -le $width ]] || width=${#key}; done
for key in "$@"; do
  if [[ -z "${!key+x}" ]]; then env_state="missing"
  elif [[ -z "${!key}" ]]; then env_state="empty"
  else env_state="set"
  fi
  dot="$(file_state "${root}/.env" "$key")"
  local_="$(file_state "${root}/.env.local" "$key")"
  printf '%-*s  environment:%s  .env:%s  .env.local:%s\n' "$width" "$key" "$env_state" "$dot" "$local_"
  [[ "$env_state" == set || "$dot" == set || "$local_" == set ]] || rc=1
done
exit "$rc"
