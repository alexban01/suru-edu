---
name: review-round
description: Run one round of the review loop on the current branch — an independent review of the committed tree before the first push, or a round of findings on an open pull request. Fixes every finding in one commit, verifies it, reports a per-finding resolution table and publishes once. Use before pushing a non-trivial branch, when a PR has unanswered review findings, or when asked to get a PR ready to merge. It does not merge unless that was delegated.
---

# review-round

Rule: `docs/process/review-response.md`. Brief for the reviewer:
`docs/process/code-review.md`.

## Round 0 — before the first push

1. `make ci` on the tree you will commit. Commit everything.
2. Get an independent review of the **committed** tree: `make review`
   (`tools/harness/review-local.sh`), or launch the `reviewer` role with fresh
   context, or ask a person. Give it the commit, the plan or issue, and nothing of your
   own conclusions.
3. Treat its findings as a round (below). On a passing verdict: push, open the
   PR with the verdict line and what was verified.

## A round on an open PR

1. **Check state first.** The PR is open; read CI results and the full review
   text. If a review did not run or gave no verdict, read its log: a missing
   credential or a skipped step is a matter for a person, not a finding.
2. **Bring the branch up to date** with its base when it is behind; resolve
   conflicts by reading both sides, never by taking one side blindly.
3. **Verify each finding** against the code. A finding is a claim.
4. **Fix all of them in one commit.** A fix that changes documented behaviour
   updates the document in the same commit.
5. **Verify the commit**: `make ci`, and for a non-trivial round an
   independent review of the commit.
6. **Write the table**:

   | # | Disposition | Change made | Evidence |
   |---|---|---|---|
   | 1 | Fixed | ... | command -> output |
   | 2 | Refuted | none | the line that shows it is wrong |
   | 3 | Deferred -> #N | none | why it clears the issue bar |

   Dispositions: Fixed, Refuted, No change, Deferred -> issue, Noted.
7. **Publish once**: push the single commit; the person posts the table as
   one comment (review answers are part of the graded discussion).

## Stop and ask

- three rounds without a passing verdict;
- a fix would rest on something you cannot verify, or you do not know the fix;
- a finding asks for a change to a guard, a rule, CI or a tier invariant, or
  for accepting a risk;
- a push would need a bypass of any check.

Say what would unblock the loop. Work already done stays committed locally.

## Never

Bypass a required check, change branch protection, edit the review mechanism
itself, rewrite pushed history, or merge without delegation for this PR.
