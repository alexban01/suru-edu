# suru-edu — architecture

What the system **is now**, as a map for the fit check
(`docs/process/fit-gate.md`). Present tense, no history. Detail lives in each
tier's `README.md` and `docs/`; this file links there instead of repeating it.

## Purpose

A layered security monitoring platform for a small network, built from a
commodity firewall and one Linux host: traffic is inspected at the perimeter,
normalised to ECS v8, indexed in OpenSearch and shown in dashboards. It is
also the course project of the ULBS Cybersecurity Master labs: students fix
defects and add detection content through graded pull requests.

## Terms

| Term | Means | Not |
|---|---|---|
| Tier | One of the four top-level directories, each with one role | A deployment host: tiers 3 and 4 share one host |
| Platform | The firewall OS a Tier 1 driver targets: `pfsense` or `opnsense` | The Docker host |
| Render | `tier2-telemetry/build/render.sh` merging Tier 2 policy into Tier 1 templates, or into Tier 3 Security Analytics artefacts | Deploying them |
| Detection content | Sigma rules, Suricata custom rules, Zeek scripts, OpenSearch detectors and correlations | Ingest pipelines |
| Agent harness | `AGENTS.md`, `docs/process/`, `.agents/`, `tools/harness/`, `.githooks/`: how AI agents work in this repository | `lib/bash/test-harness.sh`, the shell test library |

## Components

| Component | Path | Responsibility | Talks to |
|---|---|---|---|
| T1 Perimeter | `tier1-perimeter/` | Render and deploy to the firewall: platform drivers, templates, syslog-ng mTLS forwarder, safety timer | the firewall over SSH and its API; reads T2 through the render |
| T2 Telemetry | `tier2-telemetry/` | All security policy and detection content, and the render pipeline | nothing at run time; rendered into T1 and T3 |
| T3 Core | `tier3-core/` | Logstash ingest to ECS v8, OpenSearch and Dashboards, GeoIP, Security Analytics | receives syslog over mTLS from the firewall |
| T4 Operations | `tier4-operations/` | Single Root CA (PKI), nginx front door, Prometheus, Grafana, Alertmanager | reads T3 health and metrics; never in the data path |
| Terraform | `terraform/` | Optional self-hosted environments: OpenSearch, networking, certificate modules (`terraform/README.md`) | — |

```mermaid
flowchart LR
  t2[T2 policy and content] -- render --> t1[T1 rendered config]
  t1 -- deploy over SSH and API --> fw[Firewall: Suricata, Zeek, pfBlockerNG]
  fw -- syslog-ng over mTLS --> ls[T3 Logstash: ECS v8]
  ls --> os[(T3 OpenSearch)]
  os --> dash[Dashboards and Security Analytics]
  t2 -- render --> sa[T3 detectors and correlations]
  sa --> os
  pki[T4 Root CA] -. signs .-> fw
  pki -. signs .-> ls
  t4[T4 front door and monitoring] -. reads health .-> os
```

## Main flows

1. **Policy to the firewall** — edit in `tier2-telemetry/`; `make -C
   tier1-perimeter render PLATFORM=<platform>`; `make -C tier1-perimeter
   deploy PLATFORM=<platform>` pushes `tier1-perimeter/rendered/<platform>/`
   to the device (`tier1-perimeter/README.md`, "Operator Workflow").
2. **Events to the index** — the firewall forwards over syslog-ng mTLS;
   `00-input-*.conf` tags `suru.log_type`; one pipeline per type normalises to
   ECS v8; unmatched events go to `90-deadletter.conf`
   (`tier3-core/config/logstash-pfsense/pipelines/README.md`).
3. **Detection** — Sigma rules (Layer 1) bind to index patterns through
   detectors (Layer 2) and field mappings (Layer 3), rendered for OpenSearch
   Security Analytics (`tier2-telemetry/sigma/README.md`).
4. **Deploy order** — PKI, then Tier 3, then Tier 4, then Tier 1
   (`INSTALL.md`).

## Invariants

- Tier 2 is the sole authority for security policy; no policy in Tier 1
  (Invariant 11, `tier2-telemetry/README.md`).
- Tier 4 never participates in the data plane (`tier4-operations/README.md`,
  "Tier Boundary").
- Every indexed event is ECS v8 and `@timestamp` is the event's time
  (`CONTRIBUTING.md`, "Logging").
- Sigma rules use only fields in `suru-ecs-template.json` and carry ATT&CK
  tactic and technique tags and `falsepositives` (enforced by
  `tier2-telemetry/sigma/validate-sigma-rules.sh` in CI).
- Suricata custom SIDs are in 9990000–9999999
  (`tier2-telemetry/suricata/README.md`).
- Containers run non-root with `cap_drop: [ALL]`, `no-new-privileges`, pinned
  images and no `docker.sock` (`CONTRIBUTING.md`, "Standards by file type").
- Every action in a workflow is pinned to a commit
  (`tools/harness/check-action-pins.sh`).

## One way to do it

| Job | The mechanism |
|---|---|
| Every local check before a push | `make ci` (`tools/harness/ci-local.sh`) |
| Turning T2 content into deployable artefacts | `tier2-telemetry/build/render.sh` |
| Pushing to a firewall | `tier1-perimeter/scripts/deploy.sh` and its platform driver |
| Certificates | `tier4-operations/pki/scripts/generate-certs.sh` (one Root CA) |
| Deploying T3 and T4 services | each tier's `scripts/deploy.sh` |
| PASS/FAIL in a shell test | `lib/bash/test-harness.sh` |
| Secrets in the repository | SOPS with age (`.sops.yaml`, `make sops-edit`) |

## Known gaps

Tracked as issues: OPNsense parity with pfSense (#15) and its open defects
(#8, #14); the remaining open bugs are listed in the issue tracker.
