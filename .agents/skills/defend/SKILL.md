---
name: defend
description: Rehearse defending a change before its pull request — asks the person the questions a reviewer or the professor would ask about the root cause, the fix, the test, the evidence and the alternatives, one at a time, without giving the answers, then reports the gaps to close. Start only when a person asks (for example "defend my change" or "quiz me on this PR").
disable-model-invocation: true
---

# defend

Rule it serves: `docs/process/ai-assistance.md`. Students are accountable for
every line and are probed on work that looks produced without their
understanding (`README.md`, "You must understand what you submit").

## 1. Read the change, not the session

Read the committed diff against `upstream/main` (or `origin/main`), the
linked issue and the PR description draft. Do not use what you remember of
how the change was written: the questions are about what the diff does.

## 2. Ask, one question at a time

Five to eight questions, most important first, drawn from:

- **Root cause.** What was wrong, and where? Why did it fail on this platform
  and not the other? What would have happened without the fix?
- **The fix.** Why this line and not a nearby one? What does this flag,
  keyword or field do? What happens on the second run, on a partial failure,
  on revert?
- **The test.** What does it assert? Does it fail without the fix? What does
  it not cover?
- **Evidence.** Which output shows the before and the after? On which
  platform and version?
- **Detection content.** Which ATT&CK technique and why that one? What is the
  positive sample, the negative sample, the noisiest false positive and its
  tuning?
- **Alternatives.** What other fix was possible, and why was it rejected?
- **Course link.** Which lab topic does this apply (`README.md`, "Where your
  lab work applies")?

Ask the person to answer in their own words, without the assistant. Do not
hint, do not grade each answer as it comes, and do not answer for them.

## 3. Report

After the last answer, one table: question, what the answer covered, what
it missed, and the file and line that holds the missing piece. Then explain
each gap until the person can state it back. Suggest a change to the PR
description where an answer revealed something it should say.

## Never

Write the answers into the pull request for the person, or soften a gap
because the person is close to a deadline.
