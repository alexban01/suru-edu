---
name: tdd
description: Build behaviour test first — agree where the tests touch the code, then one behaviour per cycle, a failing test seen to fail, the least code that passes, a refactor only while green. Bans tests that restate the code, expected values computed by the code under test, mocks of code the project owns, and writing all the tests before any code. Use when writing or changing code whose behaviour a test can pin down; not for configuration, documents or one-off scripts.
---

# tdd

Rules it serves: `docs/process/verification.md` (a test is seen to fail
before it is trusted to pass), the rule for the file type in
`docs/process/scoped/`, and the project's test commands in `AGENTS.md`
("Commands").

What it prevents: tests written after the code that pass because they
describe the code, not the behaviour, and so never fail when it breaks.

## 1. Agree where the tests touch the code

Before the first test, write down the interfaces the tests will drive: the
public function, command, endpoint or message that a caller uses. Prefer the
highest one that is fast and deterministic; fewer is better. Confirm it with
the person in one line. A test never reaches into private state.

In this repository a shell test is a file named `tests/test-<name>.sh` beside
the code it tests, sources `lib/bash/test-harness.sh` and ends with
`test_summary`; `tools/verify.local.sh` and CI pick it up by name. Driver
stages are tested against stubbed `ssh` and API calls, as the existing tests in
`tier1-perimeter/scripts/lib/tests/` do: no network, no firewall.

If no interface can be driven by a test without a live system, that is a
design finding: say so before writing code around it.

## 2. One cycle per behaviour

1. **Red.** Write one test for one behaviour, through the agreed interface.
   Run it and see it fail for the expected reason (an assertion, not a typo
   or an import error).
2. **Green.** Write the least code that makes it pass. Run it; run the tests
   near it.
3. **Refactor**, only while green: remove duplication, name things. Run the
   tests again after each step.

Then the next behaviour. Do not write the next test before this one passes.

## 3. What a test may not do

| Not this | Because | Instead |
|---|---|---|
| Assert what the code does line by line, or that a private function was called | It passes when the behaviour breaks and fails when the code is tidied | Assert the outcome a caller sees |
| Compute the expected value with the code under test, or copy it from a run | It can only agree with itself | Take the expected value from the specification, a worked example or a second method |
| Mock a module the project owns | The mock drifts from the real thing and the test keeps passing | Use the real module; replace only what crosses the process boundary (network, clock, randomness, file system) with a fake checked against real behaviour |
| Write every test first, then every piece of code | Nothing tells you which test the design broke | One cycle at a time |
| Snapshot a whole output | Any change fails it, so it gets regenerated without reading | Assert the fields that carry the behaviour |
| Depend on order, time of day or another test's leftovers | It fails on someone else's machine | Each test sets up what it needs |

## 4. Finish

Run the full suite and the verifier for what you touched (`make verify`, or
`tools/harness/verify.sh --only <type>`). Report the behaviours covered, the
interface each test drives, and anything left untested with the reason.
