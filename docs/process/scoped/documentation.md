---
description: Documentation — current state, one home per fact, working links.
globs: "**/*.md, **/*.mdx"
---

- Describe what is true now, in the present tense. No history, no dates, no narrative of how it was decided (`docs/process/neutral-authoring.md`).
- One home per fact; link to it instead of repeating it. Replace outdated text; do not append a note beside it.
- Commands are copied from a run that worked, with their real flags. Paths and names exist.
- No real hostnames, addresses, personal or customer names; use documentation values (`example.com`, `192.0.2.0/24`).
- Diagrams are code in the file (Mermaid), changed in the same PR as the flow they show.
- A stub or `TODO` carries an issue number or is removed.
- Text addressed to a future AI agent does not belong in a document (`docs/process/output-integrity.md`).
- Verify: `bash tools/harness/check.sh` (named paths exist); links resolve.
