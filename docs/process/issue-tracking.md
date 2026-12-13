# Issues come before fixes

Applies to every task. In this repository an issue is part of the graded work
(`README.md`, "Documentation"): a precise report with evidence, written before
the fix, and linked from the pull request that resolves it.

## 1. When an issue is needed

- **Before a fix.** The defect or detection gap is described with evidence in
  an issue first; the pull request links it (`Fixes #N`).
- **For a finding outside the current change** that is actionable and worth
  doing later. The bar, at least one of: it changes a result (wrong output, a
  false pass, data lost or misrouted, a rule that never fires); it carries a
  security or operational risk; it fails or blocks a deploy, a run or CI; it
  needs its own pull request.

Below the bar (a stale comment, wording, an unused variable): fix it in the
current change only if that change already touches the line and the fix is
part of the same problem; otherwise mention it in the pull request and move
on. A review finding of Medium or above is fixed in the change or gets its
own issue.

## 2. Search first

```bash
gh issue list --repo cybrd0ne/suru-edu --search "<keywords>" --state all --limit 20
```

An open match gets a comment with the new evidence. A duplicate is not opened.

## 3. What an issue contains

Use the templates in `.github/ISSUE_TEMPLATE/`.

1. **Title** — `fix:` or `feat:`, the component and the problem, searchable.
2. **Context** — platform and version (OPNsense 25.x, pfSense CE 2.x), tier,
   file, the stage or pipeline.
3. **Reproduction and evidence** — the exact steps and their output, scrubbed
   (`neutral-authoring.md`); or "insufficient evidence" and what to check
   (`evidence-based-claims.md`).
4. **Impact** — what breaks, what is at risk.
5. **Proposed fix and acceptance criteria** — what done means, as a command
   and its expected output where possible.

Use existing labels (`bug`, `enhancement`, `opnsense`, `pfsense`,
`detection-content`, `documentation`); do not invent one.

## 4. Who opens it

Issues are public and count as the person's work. An agent drafts the issue
text and shows it; the person opens it, or tells the agent to. An agent never
closes or edits an issue it was not asked to work on.

## 5. Closing the loop

- The pull request references its issue (`Fixes #N`).
- A stub in code or documents carries its issue number in the same change:
  `[STUB: <reason> #N]`. No stub without one.
- An issue never replaces what the current change owes: its own test, its own
  documents, its own evidence.

End a session by naming the issues drafted or opened.
