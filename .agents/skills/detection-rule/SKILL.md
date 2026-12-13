---
name: detection-rule
description: Write or change a Sigma rule, Suricata custom rule or Zeek detection script so it meets this repository's contract and its evaluation criteria — the threat and its ATT&CK tactic and technique, ECS fields that exist in the index template, a positive and a negative sample, false-positive sources and tuning, the native validator. Use when adding or editing anything under tier2-telemetry/sigma, suricata/custom-rules or zeek/scripts.
---

# detection-rule

Rules it serves: `docs/process/scoped/detection-content.md`,
`docs/process/evidence-based-claims.md`, `docs/process/ai-assistance.md`.

What it prevents: a rule that imports cleanly and never fires (a field the
index does not have), a rule that fires on everything, and a public rule
resubmitted under a new identifier.

## 1. The threat first

Write down, before any rule text:

- what behaviour is detected, in one sentence, and why it matters on a small
  network;
- the ATT&CK tactic and technique (`TA####`, `T####`), checked on the ATT&CK
  site, not from memory;
- which engine sees it: Suricata inline, Zeek passively, or a Sigma rule over
  events already indexed. Read the existing content for the same technique
  (`grep -rn 'T1071' tier2-telemetry/`) and say how the new rule differs.
  Duplicating an existing detection is a fit finding (`docs/process/fit-gate.md`).

## 2. Fields and data that exist

- Sigma: list every field the rule needs, then check each one:
  `grep -A3 '"<field-leaf>"' tier3-core/config/opensearch/index-templates/suru-ecs-template.json`.
  A field that is not there stops the rule: say so and ask, never invent one.
- Suricata: the next free SID in 9990000–9999999
  (`grep -rhoE 'sid:999[0-9]{4}' tier2-telemetry/suricata/ | sort | tail -1`),
  and the keywords for the protocol buffer you match.
- Zeek: the event the script hooks and the log it reads; thresholds as
  `&redef` constants; the Notice it raises.

## 3. Samples before the rule is called done

- A **positive** sample that must trigger: a log line or event in ECS form
  for Sigma, a PCAP or a reproducible traffic recipe for Suricata and Zeek,
  produced on the person's lab.
- A **negative** sample that must not: the nearest benign look-alike (a long
  but legitimate CDN name for a DNS-length rule, the router's own DoH for a
  DoH rule).
- The false-positive sources an operator will meet, and the tuning knob for
  each (a threshold constant, a pass list, an allowlist entry).

The person runs the samples; record their output for the pull request.

## 4. Write it to the contract

Follow `tier2-telemetry/sigma/README.md` ("Mandatory rule fields"),
`tier2-telemetry/suricata/README.md` and `tier2-telemetry/zeek/README.md`.
Header comment: threat, tactic and technique, data source, validation command.
Update the directory layout table in that README when it lists rules.

## 5. Validate

```bash
bash tier2-telemetry/sigma/validate-sigma-rules.sh        # Sigma: contract, tags, falsepositives
sigma check <file>                                         # when sigma-cli is installed
suricata -T -S <file.rules>                                # Suricata, when installed
zeek -s <file.zeek>                                        # Zeek, when installed
bash tier2-telemetry/build/tests/test-render.sh --verbose  # the render still produces its artefacts
make ci
```

A validator that is not installed did not run: say which, and give the
person the command to run on their lab.

## 6. The pull request

Threat, tactic and technique, both samples with their output, the
false-positive list and tuning, and what differs from any public rule that
inspired it. Then offer the `defend` skill.
