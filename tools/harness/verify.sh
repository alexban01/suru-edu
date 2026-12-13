#!/usr/bin/env bash
#
# verify.sh — code verification by asset type. It looks at what the repository
# contains, runs the verifier for each type it finds, and reports one line per
# verifier. The same script runs locally (make verify, make ci) and in CI, so a
# repository of shell scripts, an application, infrastructure code, plain
# configuration or a website is verified by the same entry point.
#
# Usage: tools/harness/verify.sh [--changed <base-ref>] [--only <t1,t2>] [--strict] [--list]
#   --changed <ref>  decide which types to verify from the files that differ
#                    from the merge base with <ref> (default: every file)
#   --only <types>   run only these types (comma-separated)
#   --strict         a verifier whose tool is not installed FAILS instead of
#                    being skipped (also: HARNESS_VERIFY_STRICT=1). Use in CI
#                    once the workflow installs the tools the project needs.
#   --list           print the detected types and exit
#
# Types, what selects them, and what runs:
#   secrets     always           built-in scan for private keys and well-known
#                                token shapes; gitleaks when installed
#   shell       *.sh, .githooks  bash -n; shellcheck --severity=warning
#   json        *.json           jq empty
#   yaml        *.yml, *.yaml    yamllint (relaxed; errors fail, warnings do not)
#   workflows   .github/workflows, .github/actions
#                                tools/harness/check-action-pins.sh; actionlint
#   python      *.py             ruff check; mypy when configured; pytest when
#                                tests exist
#   node        package.json     npm run lint | typecheck | test | build, each
#                                when the script is defined
#   go          go.mod           go vet ./...; go test ./...
#   terraform   *.tf             terraform (or tofu) fmt -check; validate in
#                                each initialised root; tflint
#   docker      Dockerfile*, compose files
#                                hadolint; docker compose config
#   helm        Chart.yaml       helm lint
#   web         *.html           html-validate or htmlhint
#   markdown    *.md             markdownlint-cli2 or markdownlint
#   project     tools/verify.local.sh, when present: the project's own checks
#
# Skip a type for a run: HARNESS_VERIFY_SKIP="yaml,markdown".
# Exit 0 when nothing failed; 1 when a verifier failed (or, with --strict, a
# tool was missing); 2 on a usage error.

set -euo pipefail
IFS=$'\n\t'

here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
root="$(git rev-parse --show-toplevel 2>/dev/null)" || { printf 'verify: not a git working tree\n' >&2; exit 2; }
cd -- "${root}"

changed="" only="" strict="${HARNESS_VERIFY_STRICT:-0}" list="false"
while (($#)); do
  case "$1" in
    --changed) changed="${2:?--changed needs a ref}"; shift 2 ;;
    --only) only="${2:?--only needs a list}"; shift 2 ;;
    --strict) strict=1; shift ;;
    --list) list="true"; shift ;;
    -h | --help) sed -n '3,45p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) printf 'verify: unknown argument: %s\n' "$1" >&2; exit 2 ;;
  esac
done

files="$(mktemp)"
out="$(mktemp)"
trap 'rm -f -- "${files}" "${out}"' EXIT

# Tracked files plus untracked ones that are not ignored; with --changed, the
# files that differ from the merge base (and uncommitted changes).
if [[ -n "${changed}" ]]; then
  base="$(git merge-base HEAD "${changed}" 2>/dev/null)" || { printf 'verify: cannot find a merge base with %s\n' "${changed}" >&2; exit 2; }
  { git diff --name-only --diff-filter=d "${base}" --; git ls-files -o --exclude-standard; } | sort -u > "${files}"
else
  git ls-files -co --exclude-standard | sort -u > "${files}"
fi
# Only files that exist (a tracked file may be deleted in the working tree).
existing="$(mktemp)"
while IFS= read -r f; do [[ -f "$f" ]] && printf '%s\n' "$f"; done < "${files}" > "${existing}"
mv -- "${existing}" "${files}"

have() { grep -qE -- "$1" "${files}"; }
select_files() { grep -E -- "$1" "${files}" || true; }

types=""
add() { types="${types}${types:+ }$1"; }
add secrets
have '(\.sh$|^\.githooks/)' && add shell
have '\.json$' && add json
have '\.ya?ml$' && add yaml
have '^\.github/(workflows|actions)/.*\.ya?ml$' && add workflows
have '\.py$' && add python
have '(^|/)package\.json$' && add node
have '(^|/)go\.mod$' && add go
have '\.tf$' && add terraform
have '(^|/)(Dockerfile[^/]*|[^/]*\.Dockerfile|(docker-)?compose[^/]*\.ya?ml)$' && add docker
have '(^|/)Chart\.yaml$' && add helm
have '\.html?$' && add web
have '\.md$' && add markdown
[[ -f tools/verify.local.sh ]] && add project

wanted() {
  local t="$1"
  case ",${HARNESS_VERIFY_SKIP:-}," in *",${t},"*) return 1 ;; esac
  [[ -z "${only}" ]] && return 0
  case ",${only}," in *",${t},"*) return 0 ;; esac
  return 1
}

if [[ "${list}" == "true" ]]; then
  for t in ${types// /$'\n'}; do wanted "$t" && printf '%s\n' "$t"; done
  exit 0
fi

passed=0 failed=0 skipped=0
report() { printf '  %-5s %-10s %s\n' "$1" "$2" "$3"; }

# run <type> <label> <tool> <command...>: run the command when <tool> is on
# PATH ("-" for none needed); print its output only when it fails.
run() {
  local type="$1" label="$2" tool="$3" rc=0
  shift 3
  if [[ "${tool}" != "-" ]] && ! command -v "${tool}" >/dev/null 2>&1; then
    if [[ "${strict}" == "1" ]]; then
      report FAIL "${type}" "${label}: ${tool} is not installed (strict)"
      failed=$((failed + 1))
    else
      report SKIP "${type}" "${label}: ${tool} is not installed"
      skipped=$((skipped + 1))
    fi
    return 0
  fi
  "$@" > "${out}" 2>&1 || rc=$?
  if [[ "${rc}" -eq 0 ]]; then
    report PASS "${type}" "${label}"
    passed=$((passed + 1))
  else
    report FAIL "${type}" "${label} (exit ${rc})"
    # awk reads to the end: a reader that stops early (head) would break the
    awk 'NR <= 200 { print "        " $0 }' "${out}"
    failed=$((failed + 1))
  fi
}

# each <command...>: the command once per file name on stdin; fails if any does.
each() {
  local rc=0 f
  while IFS= read -r f; do "$@" "$f" || rc=1; done
  return "${rc}"
}

# Directories that hold a file matching the pattern, vendored trees left out.
dirs_of() {
  select_files "$1" | grep -vE '(^|/)(node_modules|vendor|\.terraform|\.venv|dist|build)/' \
    | while IFS= read -r f; do dirname -- "$f"; done | sort -u
}

# --- verifiers ----------------------------------------------------------------

secrets_scan() {
  # Shapes that are never legitimate in a tracked file. The patterns are split
  # so this script does not match itself.
  local pat rc=0
  pat='-----BEGIN ([A-Z]+ )?PRIVATE'' KEY-----|AKIA[0-9A-Z]{16}|gh[pousr]_[A-Za-z0-9]{36,}|github_pat''_[A-Za-z0-9_]{22,}|xox[baprs]-[A-Za-z0-9-]{10,}|-----BEGIN PGP PRIVATE'' KEY BLOCK-----'
  # A match whose line holds a placeholder word (CHANGE_ME, example, ...) is
  # an example value, as in .env.example, not a key.
  local fake='example|sample|placeholder|dummy|fake|redacted|change_?me|your[-_]'
  while IFS= read -r f; do
    grep -Iq . "$f" 2>/dev/null || continue
    if grep -nE -- "${pat}" "$f" /dev/null | grep -viE -- "${fake}" | cut -c1-120 | grep .; then rc=1; fi
  done < "${files}"
  return "${rc}"
}

verify_secrets() {
  run secrets "private keys and token shapes" - secrets_scan
  if command -v gitleaks >/dev/null 2>&1; then
    run secrets "gitleaks" gitleaks gitleaks dir --no-banner --redact .
  fi
}

verify_shell() {
  local list
  list="$(select_files '(\.sh$|^\.githooks/)')"
  run shell "bash -n" - each bash -n <<< "${list}"
  # shellcheck disable=SC2086  # the list is one file name per line; IFS has no space
  run shell "shellcheck" shellcheck shellcheck --severity=warning -x ${list}
}

verify_json() {
  local list
  list="$(select_files '\.json$' | grep -vE '(^|/)(tsconfig[^/]*|jsconfig|devcontainer|\.eslintrc)\.json$|(^|/)\.vscode/|(^|/)node_modules/' || true)"
  # A file that starts with a # comment is an OpenSearch Dev Tools request
  # (comments, then PUT <path> and a JSON body), not a JSON document.
  list="$(while IFS= read -r f; do [[ -z "$f" ]] || [[ "$(head -c 1 -- "$f")" == "#" ]] || printf '%s\n' "$f"; done <<< "${list}")"
  [[ -n "${list}" ]] || return 0
  run json "jq empty" jq each jq empty <<< "${list}"
}

verify_yaml() {
  # Errors fail; warnings (line length, style) are printed only when an error
  run yaml "yamllint" yamllint yamllint -d relaxed .
}

verify_workflows() {
  run workflows "actions pinned to a commit" - bash "${here}/check-action-pins.sh" "${root}"
  run workflows "actionlint" actionlint actionlint
}

verify_python() {
  run python "ruff check" ruff ruff check .
  if [[ -f mypy.ini ]] || grep -qs '^\[tool\.mypy\]' pyproject.toml || grep -qs '^\[mypy\]' setup.cfg; then
    run python "mypy" mypy mypy .
  fi
  if have '(^|/)(test_[^/]*|[^/]*_test)\.py$'; then
    run python "pytest" pytest pytest -q
  fi
}

node_script() { # <dir> <script>
  jq -e --arg s "$2" '.scripts[$s] // empty' "$1/package.json" >/dev/null 2>&1
}

verify_node() {
  local d s
  while IFS= read -r d; do
    [[ -n "$d" ]] || continue
    for s in lint typecheck test build; do
      node_script "$d" "$s" || continue
      if [[ ! -d "$d/node_modules" ]]; then
        run node "$d: npm run $s" - sh -c 'echo "dependencies are not installed: run npm ci in '"$d"'"; exit 1'
        break
      fi
      run node "$d: npm run $s" npm npm --prefix "$d" run --silent "$s"
    done
  done < <(dirs_of '(^|/)package\.json$')
}

verify_go() {
  local d
  while IFS= read -r d; do
    [[ -n "$d" ]] || continue
    run go "$d: go vet" go sh -c 'cd "$1" && go vet ./...' sh "$d"
    run go "$d: go test" go sh -c 'cd "$1" && go test ./...' sh "$d"
  done < <(dirs_of '(^|/)go\.mod$')
}

verify_terraform() {
  local tf="terraform" d
  command -v terraform >/dev/null 2>&1 || { command -v tofu >/dev/null 2>&1 && tf="tofu"; }
  run terraform "${tf} fmt -check" "${tf}" "${tf}" fmt -check -recursive -diff .
  while IFS= read -r d; do
    [[ -n "$d" && -d "$d/.terraform" ]] || continue
    run terraform "$d: ${tf} validate" "${tf}" "${tf}" -chdir="$d" validate -no-color
  done < <(dirs_of '\.tf$')
  if command -v tflint >/dev/null 2>&1; then
    run terraform "tflint" tflint tflint --recursive
  fi
}

compose_config() { docker compose -f "$1" config -q; }

verify_docker() {
  local list
  list="$(select_files '(^|/)(Dockerfile[^/]*|[^/]*\.Dockerfile)$')"
  if [[ -n "${list}" ]]; then
    # shellcheck disable=SC2086
    run docker "hadolint" hadolint hadolint ${list}
  fi
  list="$(select_files '(^|/)(docker-)?compose[^/]*\.ya?ml$')"
  if [[ -n "${list}" ]]; then
    run docker "docker compose config" docker each compose_config <<< "${list}"
  fi
}

verify_helm() {
  local d
  while IFS= read -r d; do
    [[ -n "$d" ]] || continue
    run helm "$d: helm lint" helm helm lint "$d"
  done < <(dirs_of '(^|/)Chart\.yaml$')
}

verify_web() {
  local list
  list="$(select_files '\.html?$' | grep -vE '(^|/)(node_modules|dist|build)/' || true)"
  [[ -n "${list}" ]] || return 0
  if command -v html-validate >/dev/null 2>&1; then
    # shellcheck disable=SC2086
    run web "html-validate" html-validate html-validate ${list}
  else
    # shellcheck disable=SC2086
    run web "htmlhint" htmlhint htmlhint ${list}
  fi
}

verify_markdown() {
  if command -v markdownlint-cli2 >/dev/null 2>&1; then
    run markdown "markdownlint-cli2" markdownlint-cli2 markdownlint-cli2 "**/*.md" "#node_modules"
  else
    run markdown "markdownlint" markdownlint markdownlint --ignore node_modules .
  fi
}

verify_project() {
  run project "tools/verify.local.sh" - bash "${root}/tools/verify.local.sh"
}

printf '== verify: %s\n' "${types}"
for t in ${types// /$'\n'}; do
  wanted "$t" || continue
  "verify_${t}"
done

printf 'verify: %d passed, %d failed, %d skipped (tool not installed)\n' "${passed}" "${failed}" "${skipped}"
[[ "${failed}" -eq 0 ]]
