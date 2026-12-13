# Evidence-based claims

Applies to every technical statement about **this** project: what a function
or configuration does, what a log means, why something broke, "this fixes it".
It is a correctness rule. A confident wrong root cause costs a build, a deploy
or an outage per guess.

## 1. Cite project-internal evidence

A claim about how a file, component or pipeline behaves here cites what it
rests on:

- a source location (file and a name: function, key, heading),
- a command and the relevant line of its output,
- or a committed configuration or log line.

State the claim, then the evidence, inline. A claim with no citable evidence is
a guess: go and read or run, or downgrade it per §4.

**Anchors that survive edits.** In text that outlives the session (rules,
documents, code comments, skills) cite a name that can be searched for, not a
line number: lines drift with every edit above them. Line numbers are for
point-in-time text (a PR body, an issue's evidence, a session answer).

## 2. Read the artifact before describing it

Before saying what a file, script, function or format does, read that exact
artifact in this session and quote the load-bearing line. Not from its name,
not from an earlier session, not from documentation about it, not from how the
upstream project usually behaves. For a long file, extract the relevant lines
first and reason over the quotes, never over a remembered summary.

## 3. General knowledge is a hypothesis

What you know about a product, library or protocol in general is a hypothesis
to verify against this installation and this version, never a conclusion.
Installations diverge from the generic product; a version changes a default.
For external standards and APIs, use the sources the project names in
`AGENTS.md`; if it names none, say which source you used.

## 4. "Insufficient evidence" is a valid answer

When the evidence is not available (file unreadable, environment unreachable,
behaviour not observed), say so and stop:

- "Insufficient evidence to root-cause this: I could not read `<file>` or
  observe `<output>`. To confirm, run `<command>` and look for `<what>`."
- "Two readings fit what I have (`A`, `B`); `<observation>` tells them apart."

A correct "I do not know, here is how to find out" outranks a confident guess.

## 5. Show the chain for a root cause or a fix

For a non-trivial diagnosis: symptom, evidence read, mechanism, why the fix
addresses the mechanism and not only the symptom. Writing the chain exposes
the weak link before it ships. A typo fix confirmed by one verifier needs no
chain.

## 6. Two independent ways for high stakes

For a claim that would justify a destructive or irreversible action, or whose
error breaks data, security or availability, derive it two independent ways
(source reading and live observation; a static check and a behavioural probe)
and confirm they agree. Disagreement means one of them is wrong: resolve it or
fall back to §4. A build that passes does not prove the behaviour; they fail
independently.
