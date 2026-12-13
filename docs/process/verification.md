# Verification — observe, then report

Applies to every change to code, configuration, content or infrastructure,
however simple the fix looks.

## 1. Never claim success without evidence

Say what was observed, not what is believed.

| Not this | This |
|---|---|
| "The fix is complete." | "`make ci` exited 0: 42 tests passed." |
| "This should resolve it." | "The failing case now returns 200; output above." |
| "The deploy succeeded." | "The health endpoint answered `ok` after the restart." |

If a step was skipped or could not run here, say so and give the reader the
command and the expected result:

> **Verified here:** lint clean, unit tests pass.
> **Still to confirm:** run `<command>` in `<environment>`; expect `<result>`.

A syntax check or a dry run is necessary, never sufficient. Do not present
static verification as a live check.

## 2. One entry point, the same locally and in CI

`make ci` runs every check CI runs, from the same script, and verifies each
asset type the repository holds (`ci-and-gates.md` has the table). A change is
not ready to push until it passes on the exact tree being pushed. Run the
verifier for what you touched first (`bash tools/harness/verify.sh --only
shell`), then the full run.

A verifier reported as SKIP did not run: say so in the report, do not count it
as a pass.

A check that exists only in prose is not a check. When a rule can be enforced
by a test, a lint rule, a hook or a CI step, add that and shorten the prose.

## 3. Independent review for non-trivial changes

New logic, changed behaviour, anything security-relevant or able to break a
data path gets a review by a reader with fresh context, before it is reported
done: a reviewer agent that has not seen the implementing session, or a person.
The author's own re-read does not count. The reviewer works from the committed
tree, the plan and `docs/process/code-review.md`, not from the author's summary.

Skip it for documentation-only changes and one-line fixes with a deterministic
verifier, and say that you skipped it and why.

## 4. A failed check is a result

Report a failing test with its output. Never weaken, skip or delete a check to
make a change pass; if the check is wrong, fixing it is its own change with
its own reason.
