# CI, verification and gates

What stands between a change and `main`, and how to run each part locally
before CI does.

## On the pull request

`.github/workflows/ci.yml` runs on every pull request to `main`. A run from a
fork starts only after a maintainer approves it, so a red check found late
costs a round trip: run it locally first.

| Job | Required | Runs | Locally |
|---|---|---|---|
| `Lint` | yes | shellcheck on every `*.sh`; `docker compose config` on every compose file; `test-render.sh`; the Sigma deny-list and `validate-sigma-rules.sh`; `sigma check` (non-blocking) | `make verify ARGS='--only shell,docker,project'` |
| `Go test & vet` | yes | `go vet`, `go build`, `go test`; passes without running while no `go.mod` exists | `make verify ARGS='--only go'` |
| `gosec (Go SAST)` | yes | gosec per module; same `go.mod` guard | `gosec ./...` in the module |
| `Scan` | yes | Trivy filesystem scan (HIGH and CRITICAL with a fix fail); Semgrep `p/secrets`, `p/terraform`, `p/command-injection`, `p/dockerfile` (blocking) and `p/security-audit` (log only) | the `docker run` lines in `ci.yml` |
| `Harness` | no | `tools/harness/ci-local.sh`: the harness checks, verification by asset type, every `tests/test-*.sh` in the repository and the harness map test | `make ci` |

A required check must pass on a branch that is up to date with `main`.

After a merge to `main` that changes `docs/harness-map.html`, `.github/workflows/pages.yml` publishes the map, and only the map, as the GitHub Pages site, once `tools/harness/pages-check.sh` confirms the site may be public.

## Verification by asset type

`bash tools/harness/verify.sh` (`make verify`) looks at what the repository
holds and runs the verifier for each type it finds.

| Type | Selected by | Runs |
|---|---|---|
| secrets | always | built-in scan for private keys and token shapes (a line with a placeholder word such as `CHANGE_ME` is an example); `gitleaks` when installed, with `.gitleaksignore` |
| shell | `*.sh`, `.githooks/` | `bash -n`, `shellcheck --severity=warning` |
| json | `*.json` | `jq empty`; a file starting with a `#` comment is an OpenSearch Dev Tools request, not JSON, and is left out |
| yaml | `*.yml`, `*.yaml` | `yamllint` (relaxed profile; an error fails, a warning does not) |
| workflows | `.github/workflows` | actions pinned to a commit (`tools/harness/check-action-pins.sh`); `actionlint` |
| python | `*.py` | `ruff check`; `pytest` when tests exist |
| go | `go.mod` | `go vet ./...`, `go test ./...` |
| terraform | `*.tf` | `terraform` (or `tofu`) `fmt -check`; `validate` in initialised roots; `tflint` |
| docker | Dockerfiles, compose files | `hadolint`; `docker compose config` |
| web | `*.html` | `html-validate` or `htmlhint` |
| markdown | `*.md` | `markdownlint` |
| project | `tools/verify.local.sh` | the Sigma contract, every `tests/test-*.sh`, the harness map test |

- A verifier whose tool is not installed is reported as **SKIP**, loudly.
  `--strict` makes it fail. A SKIP did not run: say so in the pull request.
- `--changed upstream/main` verifies only the types among changed files;
  `HARNESS_VERIFY_SKIP="yaml,markdown"` leaves types out for one run.
- A new test script named `tests/test-<name>.sh` anywhere in the tree is
  picked up by `tools/verify.local.sh` without registration. Tests run with no
  network, no firewall and no SIEM.

## What CI cannot check

Nothing in CI reaches a firewall or a running SIEM. A claim that a deploy
stage, a pipeline or a rule works on a live system rests on evidence the
person pastes into the pull request (`verification.md`): command output, a log
line, a screenshot, before and after.

## Findings from the scanners

- **Fixing one:** update the pinned image, package or action in a normal
  change.
- **Accepting one** is the maintainer's decision, in a reviewed pull request
  with the reason. An agent never adds an ignore entry, a `nosemgrep`
  comment, `continue-on-error` or `|| true` to make a check pass.

## Bypasses

| Switch | Where | Effect |
|---|---|---|
| `--strict` / `HARNESS_VERIFY_STRICT=1` | `verify.sh` | a missing tool fails |
| `HARNESS_VERIFY_SKIP` | environment of one run | leaves verifier types out, visibly |
| `HARNESS_PROTECTED_BRANCHES`, `HARNESS_TAG_PATTERN` | environment | the protected names and the release tag pattern for the git hooks |

An agent never sets a bypass to get past a failure. It stops and asks.
