# Documents change with the code

A change is complete when its documentation is (`README.md`, "How your
contribution is evaluated"), **in the same pull request**.

## 1. What obliges an update

| Change | Update |
|---|---|
| A script, stage, make target or flag | The tier `README.md` or `docs/` page that tells a person when and how to run it; "Commands" in `AGENTS.md` if agents run it |
| A new or changed environment variable | The tier's `.env.example`, with a comment and a harmless placeholder, and the page that lists the variables |
| A component, flow or tier boundary | `ARCHITECTURE.md` and its diagram, and the tier's own architecture page where one exists (`tier3-core/docs/architecture.md`) |
| A Logstash pipeline or index | `tier3-core/config/logstash-pfsense/pipelines/README.md` and the pipeline registry (`tier3-core/docs/extending.md`, REQ-002 and REQ-009) |
| A Sigma rule, Suricata rule or Zeek script | The directory layout table in that content's `README.md` when it lists rules |
| An OPNsense stage verified or implemented | The stage's comment in the driver and `tier1-perimeter/scripts/platforms/README.md`; remove the `[STUB]` or `TODO` it replaces |
| A public contract (index name, field, container interface) | Its specification, and `BREAKING CHANGE:` in the commit |
| A working rule for agents | `docs/process/`, and the one line in `AGENTS.md` |
| A file or directory renamed | Every path that names it |

## 2. How to write the update

- Current state, present tense. Replace the old text; do not append a note
  beside it. No dates, no "previously" (`neutral-authoring.md`).
- One home per fact. Link instead of repeating: two copies drift.
- Diagrams are code (Mermaid or the ASCII already in the file), changed in the
  same pull request as the flow they show.
- Commands are copied from a run that worked.

## 3. Garbage collection

- Delete a section when the thing it describes is deleted.
- A stub, `TODO` or "coming soon" carries an issue number or is removed.
- Stale text found while working on something else is a finding
  (`issue-tracking.md`).

## 4. Before marking a pull request ready

- [ ] Documents updated for every changed behaviour, command and variable
- [ ] `.env.example` lists every new variable
- [ ] No unlinked stub or `TODO` in documents
- [ ] `make check` passes (named paths exist)
