# suru-edu

**A working, self-hosted security monitoring stack that students fix and extend through pull requests.**

[![CI](https://github.com/cybrd0ne/suru-edu/actions/workflows/ci.yml/badge.svg)](https://github.com/cybrd0ne/suru-edu/actions/workflows/ci.yml)
[![License: MPL 2.0](https://img.shields.io/badge/License-MPL%202.0-brightgreen.svg)](./LICENSE)

suru-edu is the practical project repository for the ULBS Cybersecurity Master
labs. It is real software with real defects, not a prepared exercise. You apply
what you learned in the labs on a codebase that deploys to an actual firewall
and an actual SIEM, and your grade comes from the pull requests you submit
here.

You contribute in two ways: you fix bugs in the code, and you write new
detection content. Both arrive as pull requests against `main`, both pass the
same CI pipeline and review, and both are evaluated.

---

## What you are expected to do

1. Deploy the stack in your own lab (see [INSTALL.md](./INSTALL.md)). You cannot
   find or prove a bug in software you have not run.
2. Find a defect or a detection gap. Open an issue that describes it with
   evidence before you write the fix.
3. Fork the repository, work on a branch, and open a pull request that links
   the issue.
4. Get CI green, answer the review, and revise until the change is merged.

The area with the most open work is **OPNsense support in Tier 1**. The pfSense
driver is complete. The OPNsense driver
([`tier1-perimeter/scripts/platforms/opnsense.sh`](./tier1-perimeter/scripts/platforms/opnsense.sh))
is a scaffold: several stages are marked `[STUB]` or `TODO`, were never
verified on a live OPNsense box, or do nothing. Search for those markers,
deploy with `PLATFORM=opnsense`, and compare what each stage claims with what
the firewall does afterwards. Bugs that break or block OPNsense functionality
are the most valuable fixes you can submit.

### Where your lab work applies

| You learned | You apply it here |
|---|---|
| Firewall configuration, zones, DNS and DHCP on pfSense (Module 1) | Tier 1 deploy driver, OPNsense parity, Unbound local zones |
| IDS deployment and rule writing with Suricata and Zeek (Module 1) | `tier2-telemetry/suricata/custom-rules/`, `tier2-telemetry/zeek/scripts/` |
| TLS certificates, PKI and mTLS (Modules 1 and 2) | `tier4-operations/pki/`, syslog-ng mTLS transport from the firewall to the core |
| Sigma detection engineering and ATT&CK mapping (Module 3) | `tier2-telemetry/sigma/rules/`, OpenSearch Security Analytics detectors |
| Threat intelligence sources and IOC handling (Modules 3 and 4) | `tier2-telemetry/threat-intel/`, pfBlockerNG feed categories |
| Container image and dependency scanning (Module 3) | Compose hardening baseline, Trivy and Semgrep findings in CI |
| Governed repositories, CI/CD and supply-chain controls (Module 4) | Every pull request you open here goes through those controls |
| ECS normalisation, Logstash pipelines, dashboards, alerting (Module 4) | `tier3-core/config/`, `tier4-operations/monitoring/` |

---

## How your contribution is evaluated

Evaluation is based on the pull requests you author in this repository and on
the issues and review discussion around them. A merged pull request counts in
full. An unmerged one still counts for what it demonstrates, so a well-argued
pull request that was declined is worth more than no pull request.

Four things carry the grade.

**Importance of the change.** A fix for a bug that breaks functionality on a
real firewall outweighs any number of cosmetic edits. OPNsense defects rank
highest: a stage that fails, a stub you turn into a verified implementation, a
revert path that does not restore the previous state, a setting the platform
overwrites on reload. Next come defects in the ingest pipelines, PKI handling
and deploy scripts on either platform. Typo fixes, reformatting and comment
edits are welcome but earn very little on their own.

**Quality of the pull request.** One problem per pull request, with a diff that
contains only what the fix needs. The description states the problem, the root
cause, what you changed and how you verified it. Evidence is mandatory: command
output, log lines, a screenshot from the firewall or from Dashboards, before
and after. A regression test that fails without your change and passes with it
is the strongest evidence you can give. CI must be green, commits follow
Conventional Commits, and you respond to review comments with changes or with
arguments.

**Detection content.** A new Sigma rule, Suricata signature or Zeek script is
judged on whether it detects something that matters and whether it holds up.
State the threat and map it to a MITRE ATT&CK tactic and technique. Show a
positive sample that triggers the rule and a negative sample that does not.
List the false-positive sources you expect and how an operator tunes them.
Field names follow ECS, and the rule passes the validators in CI. A rule copied
from a public ruleset with the identifier changed is not a contribution.

**Documentation.** A change is complete when its documentation is. If you alter
a script, a workflow, a configuration key or an environment variable, the tier
`README.md`, the tier `docs/` and `.env.example` change in the same pull
request. Good issues count as documentation too: a precise bug report with
reproduction steps, written before the fix, is part of your evaluated work.

Reviewing a colleague's pull request with specific, technical comments is also
visible activity and is taken into account.

Volume is not a criterion. Several small pull requests that split one fix to
inflate the count score lower than the single pull request they should have
been. The professor weighs completeness, technical complexity and the quality
of what was delivered, and applies overall judgment.

### You must understand what you submit

You may use AI assistants. You are accountable for every line. Work that looks
produced without your own understanding will be probed with targeted questions,
and you are expected to explain and defend the root cause, the fix and the test
without the assistant. State in the pull request where you used one.

### Working with an AI coding agent

The repository carries an agent harness, so Claude Code, GitHub Copilot and
Antigravity all follow the same rules here: [`AGENTS.md`](./AGENTS.md) is what
every agent reads first, with the working rules in
[`docs/process/`](./docs/process/). Agents check fit against
[`ARCHITECTURE.md`](./ARCHITECTURE.md), cite evidence for every claim, refuse
to read keys, `.env` files or firewall backups, and draft the pull request's
AI assistance section truthfully. Before you open a pull request, ask your
agent to run the `defend` skill: it asks you the questions a reviewer would.

**[Open the harness map](https://cybrd0ne.github.io/suru-edu/)**. It shows
every part of the harness by process and by who starts it (you, the agent,
the hooks, CI or the maintainer), the detection-content checks, and what was
left out and why. The page is
[`docs/harness-map.html`](./docs/harness-map.html), one self-contained file;
the `pages` workflow publishes it, and nothing else, whenever it changes on
`main`. To read it from a clone: `open docs/harness-map.html` (macOS) or
`xdg-open docs/harness-map.html` (Linux).

---

## Contribution workflow

The step-by-step guide, from forking to the merged PR, is in
[HOW-TO-CONTRIBUTE.md](./HOW-TO-CONTRIBUTE.md). The rules every PR is held to are in
[CONTRIBUTING.md](./CONTRIBUTING.md). In short:

```bash
# 1. Fork on GitHub, then clone your fork
git clone https://github.com/<your-user>/suru-edu.git
cd suru-edu
make install-hooks                          # conventional commit + sign-off, no push to main

# 2. Branch from main
git switch -c fix/opnsense-<short-name>     # or feature/<short-name>, docs/<short-name>

# 3. Change, then verify locally what CI will run
make ci                                     # shellcheck, compose, Sigma, every tests/test-*.sh, ...

# 4. Commit with a Conventional Commit message and a DCO sign-off
git commit -s -m "fix(tier1): restore unbound drop-in on OPNsense revert"

# 5. Push to your fork and open a pull request against cybrd0ne/suru-edu main
```

Never commit secrets, private keys, `.env` files, real public IP addresses or
internal hostnames. Scrub them from pasted evidence as well. This repository is
public and its history is permanent.

---

## Repository protections

The repository is public, so it is protected the way a production repository
is. These controls are the ones covered in the labs. Read them as a reference
implementation, and expect your pull request to be held to them.

| Control | What it enforces |
|---|---|
| Protected `main` | No direct pushes, no force pushes, no branch deletion. Every change arrives through a pull request. |
| Required review | One approval from a code owner ([`.github/CODEOWNERS`](./.github/CODEOWNERS)). New commits dismiss the earlier approval, and the latest push must be approved by someone other than its author. |
| Required status checks | `Lint`, `Go test & vet`, `gosec (Go SAST)` and `Scan` must pass on a branch that is up to date with `main`. |
| Resolved conversations | Every review thread is resolved before merge. |
| Linear, signed history | Squash merge only. Commits on `main` carry a verified signature. |
| Workflow approval for forks | CI on a pull request from a fork runs only after a maintainer approves the run. |
| Least-privilege CI | The workflow token is read-only by default. Actions are pinned to a full commit SHA, and only an allow-list of actions can run. |
| Secret scanning with push protection | A pushed credential is blocked before it lands. |
| Dependency and code scanning | Dependabot alerts and updates, Trivy and Semgrep on every pull request. |
| Private vulnerability reporting | Security issues go through [SECURITY.md](./SECURITY.md), not public issues. |

If you find a way around one of these controls, that is a finding. Report it
privately through SECURITY.md. It counts as a contribution.

---

## What the software does

The stack turns a commodity firewall and a small Linux host into a layered
security monitoring platform. Traffic is inspected at the perimeter, normalised
to one schema, stored in a search engine and shown in dashboards, on hardware
you own.

- Inline intrusion detection and prevention at the perimeter (Suricata, ET Open and Talos rules).
- Passive network telemetry (Zeek) for DNS, DHCP, HTTP, TLS, connections and files.
- DNS and IP reputation blocking (pfBlockerNG) with threat-feed aggregation.
- Behavioural detection through Sigma rules mapped to MITRE ATT&CK.
- Every event normalised to Elastic Common Schema (ECS) v8, indexed in OpenSearch, browsable in OpenSearch Dashboards.
- GeoIP and ASN enrichment of public addresses (MaxMind GeoLite2).
- Mutual-TLS log transport from the perimeter to the core, signed by a single Root CA.
- Prometheus, Grafana and Alertmanager monitoring behind one nginx front door.

Everything is driven by idempotent shell scripts and Docker Compose.

### Architecture

| Tier | Directory | Role | Components |
|------|-----------|------|------------|
| **T1 Perimeter** | [`tier1-perimeter/`](./tier1-perimeter/) | First line of defence on the router | pfSense / OPNsense, Suricata IPS, Zeek NSM, syslog-ng mTLS forwarder |
| **T2 Telemetry** | [`tier2-telemetry/`](./tier2-telemetry/) | Detection content | Suricata rule selection and custom rules, Sigma rules, Zeek scripts, pfBlockerNG feeds |
| **T3 Core** | [`tier3-core/`](./tier3-core/) | Analytics and storage | OpenSearch and Dashboards, Logstash pipelines, ECS v8 templates, GeoIP enrichment |
| **T4 Operations** | [`tier4-operations/`](./tier4-operations/) | Control plane | PKI (single Root CA), nginx front door, Prometheus / Grafana / Alertmanager |

New capabilities go inside the tier they belong to. Each tier has its own
`README.md` and `docs/` with operational detail.

### Quick start

Prerequisites, environment variables and per-tier verification are in
[INSTALL.md](./INSTALL.md). The deployment order is:

```bash
# 1. Certificates (single Root CA, run once)
bash tier4-operations/pki/scripts/generate-certs.sh --verbose

# 2. Tier 3: core analytics stack
bash tier3-core/scripts/deploy.sh deploy --verbose
bash tier3-core/scripts/deploy.sh check

# 3. Tier 4: front door and monitoring
bash tier4-operations/scripts/deploy.sh deploy --verbose
bash tier4-operations/scripts/deploy.sh check

# 4. Tier 1: perimeter
make -C tier1-perimeter deploy-full PLATFORM=opnsense VERBOSE=true   # or PLATFORM=pfsense
```

You need a pfSense or OPNsense firewall (a virtual machine is fine), a Linux
host with Docker and Compose v2 (8 GB RAM minimum, 16 GB recommended, about
50 GB of disk), and `bash`, `openssl`, `make` and SSH access to the firewall.
Deploy only against lab systems you own.

The front door serves its landing page from a content repository you provide
(`CONTENT_REPO_URL` in `tier4-operations/.env`). No default content repository
ships with this project.

---

## Where detection content lives

| Content | Location | Validate with |
|---|---|---|
| Sigma rules | `tier2-telemetry/sigma/rules/<tactic>/` | `bash tier2-telemetry/sigma/validate-sigma-rules.sh` |
| Suricata custom rules (SID range 9990000 to 9999999) | `tier2-telemetry/suricata/custom-rules/` | `suricata -T -S <file>` |
| Zeek scripts | `tier2-telemetry/zeek/scripts/` | `zeek -s <file>` |
| OpenSearch detectors and correlations | `tier2-telemetry/opensearch/` | `bash tier2-telemetry/build/tests/test-render.sh` |
| Logstash pipelines | `tier3-core/config/logstash-*/pipelines/` | the pipeline tests next to them |

Read the `README.md` in each of those directories before you write a rule. They
define the field contract your rule has to meet.

---

## License and scope

The code is licensed under the **Mozilla Public License, v. 2.0**
([LICENSE](./LICENSE)). By opening a pull request you agree that your
contribution is licensed under the same terms.

This is defensive security tooling for teaching. It is provided without
warranty and is not meant to protect a production network as it stands.
