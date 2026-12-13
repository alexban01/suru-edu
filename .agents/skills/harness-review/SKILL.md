---
name: harness-review
description: Periodic review and garbage collection of the development harness — AGENTS.md, docs/process rules, skills, roles, guards, permission settings and the harness map. Use every few months, after a major model release, when instructions feel ignored, when permission prompts become noisy, or when asked to audit or slim the harness. Start only when a person asks. Reports findings and proposes changes; it does not edit AGENTS.md or guards without approval.
disable-model-invocation: true
---

# harness-review

Rule: `docs/process/harness-maintenance.md`. The harness should get smaller as
models and checks improve. Each line in it encodes an assumption that may no
longer hold.

## 1. Measure

```bash
bash tools/harness/check.sh
wc -l AGENTS.md docs/process/*.md .agents/skills/*/SKILL.md
bash tools/tests/test-harness-map.sh
```

Report: always-loaded lines (`AGENTS.md` plus what tool pointer files add),
rule and skill sizes against their budgets, and whether the map lists every part.

## 2. Look for

| Finding | Test | Proposal |
|---|---|---|
| Compensation for an old limitation | The rule exists because a model once failed at something | Remove it on a branch, run a few representative tasks, keep it out if nothing regresses |
| Prose a machine could enforce | "always", "never", "must" about something checkable | Add the test, hook or CI step; cut the prose to one line |
| Duplicate or contradiction | The same fact in two files, or two rules that disagree | One home; link from the other |
| Repository overview text | Describes what reading the tree shows | Delete; keep only what cannot be inferred |
| Stale path or command | Names a file, flag or target that no longer exists | Fix or delete (`check.sh` catches paths in backticks) |
| Dead rule | Not indexed in `AGENTS.md`, or never triggered | Index it or delete it |
| Adapter carrying its own rule | A tool pointer file says something the source does not | Move it to the source |
| Map out of step | `docs/harness-map.html` describes a part that changed or is gone | Update its card in the same pull request |
| Student friction | Issues or review threads where a contributor fought the harness (a hook, a guard refusal, a SKIP) | Fix the message, the rule or the check |
| Current-state text with history | "previously", dates, narrative | Rewrite in the present tense |

## 3. Permission and guard posture

For each tool in use, read the committed settings and the machine-local ones.

- A local allow rule that auto-approves what a committed guard forbids (a broad
  shell or `git` allow, an interpreter allow) makes the guard decorative: list
  each one.
- A rule present in both allow and deny is dead: remove the allow.
- Deny patterns anchored to the project directory do not cover scratch
  directories outside it.
- Run the guard's tests: `bash tools/tests/test-harness-guard.sh`. A guard with
  no passing test is not a guard.
- Confirm the hook actually fires in each tool: ask the agent to write a file
  named `.env` in a scratch directory and expect a refusal.

## 4. Report

A table: finding, evidence (file and name), proposal, risk of the change. Then
the proposed diff for what needs no approval (stale paths, duplicates), and the list that needs a person: anything in `AGENTS.md`, a guard,
CI, or a rule's removal. Capture what is not done now as issues
(`docs/process/issue-tracking.md`).
