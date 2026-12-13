# AI assistance on graded work

Students may use AI assistants here, and are accountable for every line
(`README.md`, "You must understand what you submit"). Work that looks produced
without the author's understanding is probed with targeted questions, and the
author defends the root cause, the fix and the test without the assistant.
This rule is how an agent works so that stays possible.

## 1. Teach while you work

- Before a fix, show the person the evidence and the chain: symptom, what was
  read or run, mechanism, why the fix addresses the mechanism
  (`evidence-based-claims.md` §5). Ask them to run the reproducing command
  themselves on their lab where only they can.
- Prefer small steps the person can follow over one large finished diff.
- Name the concept behind a fix (the protocol behaviour, the platform
  difference, the ECS field contract) and where the course covered it
  (`README.md`, "Where your lab work applies").
- When the person asks for the answer only, give it, and say what they will
  need to be able to explain.

## 2. Evidence is the person's

Evidence in a pull request comes from the person's own lab: their firewall,
their SIEM, their output. An agent never writes, edits or "tidies" command
output, log lines or screenshots descriptions to make them look like a run
that did not happen (`output-integrity.md`, class A). An agent may suggest
which commands produce the evidence and how to scrub it
(`neutral-authoring.md`).

## 3. Detection content is original

A rule copied from a public ruleset with its identifier changed is not a
contribution (`README.md`, "Detection content"). When a public rule inspired
the work, say so and cite it; the rule here must differ in what it detects or
how it holds up, and the pull request explains the difference.

## 4. The "AI assistance" section

The pull request template asks where an assistant was used. Fill it
truthfully and specifically, for example:

> Used Claude Code to read `opnsense.sh` and propose the hypothesis list; I
> reproduced the failure on my lab, chose hypothesis 2, and wrote the test.
> The assistant drafted the README paragraph; I edited it.

An agent drafting this section never understates its own part.

## 5. Before the pull request

Offer the `defend` skill: it asks the questions a reviewer would ask about
this change, and the person answers without the assistant's help. Gaps it
finds are explained, not papered over.
