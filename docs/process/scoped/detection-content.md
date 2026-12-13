---
description: Detection content — Sigma rules, Suricata custom rules, Zeek scripts, OpenSearch detectors and correlations.
globs: "tier2-telemetry/sigma/**, tier2-telemetry/suricata/**, tier2-telemetry/zeek/**, tier2-telemetry/opensearch/**, tier2-telemetry/threat-intel/**"
---

- Detection content lives in Tier 2 only (Invariant 11, `tier2-telemetry/README.md`); Tier 1 receives it through the render.
- State the threat it detects and map it to a MITRE ATT&CK tactic **and** technique (`TA####` and `T####`), in the header comment and in the rule's own fields (`tags:` for Sigma, `metadata:` for Suricata).
- Every rule comes with a positive sample that triggers it and a negative sample that does not, the expected false-positive sources and how an operator tunes them. The pull request shows both samples running.
- Sigma: follow `tier2-telemetry/sigma/README.md`. Every field in `logsource:` and `detection:` exists in `tier3-core/config/opensearch/index-templates/suru-ecs-template.json`; check with `grep -A3 '"<field-leaf>"'` before using it. A field that does not exist imports cleanly and never matches. Raw EVE paths (`alert.*`, `suricata.eve.*`, `qtype_name`) are forbidden. Rules go in `rules/<kebab-case-tactic>/<slug>.yml` with a stable `id` never reused, and `falsepositives` filled.
- Suricata: SIDs from 9990000–9999999 only, `rev` raised on every change, one rule per physical line, `classtype` and `metadata` set. Check the SID is unused: `grep -rn 'sid:<n>;' tier2-telemetry/suricata/`.
- Zeek: a header comment with tactic and technique; detections raise a Notice; thresholds are `&redef` constants, not literals in the logic.
- A threshold or aggregation that needs more than one event belongs in the OpenSearch detector (Layer 2), not in a single-event Sigma selection.
- Original work only: a public rule with its identifier changed is not a contribution. Cite the inspiration and explain what differs (`docs/process/ai-assistance.md`).
- Indicators in a rule (domains, SNI values, hashes) are its subject and stay; addresses from your own lab do not (`docs/process/neutral-authoring.md`).
- Verify: `bash tier2-telemetry/sigma/validate-sigma-rules.sh`; `sigma check <file>` when installed; `suricata -T -S <file>`; `zeek -s <file>` (or `zeek -b`); `bash tier2-telemetry/build/tests/test-render.sh`; then `make verify`. The procedure is the `detection-rule` skill.
