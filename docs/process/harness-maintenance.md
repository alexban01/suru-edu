# Maintaining the harness

The harness is the set of files that shapes how agents work here: `AGENTS.md`,
the tool pointer files, `docs/process/`, `.agents/` (skills, roles, hook
configuration), `tools/harness/`, `.githooks/`. It is code: it changes by
branch and PR, reviewed by a person.

## One source, thin adapters

| Content | The one source | Per-tool adapter (pointer only) |
|---|---|---|
| Always-on instructions | `AGENTS.md` | `CLAUDE.md` imports it; other tools read it directly |
| Working rules | `docs/process/*.md`, indexed in `AGENTS.md` | none |
| Skills | `.agents/skills/<name>/SKILL.md` | `.claude/skills/<name>` link, made by `tools/harness/sync.sh` |
| Roles | `.agents/roles/<role>.md` | `.claude/agents/<role>.md`, `.github/agents/<role>.agent.md`, made by `tools/harness/sync.sh` |
| Rules by file type | `docs/process/scoped/<name>.md` | `.claude/rules/`, `.github/instructions/`, `.agents/rules/`, made by `tools/harness/sync.sh` |
| Guards | `tools/harness/guard.sh` | hook configuration of each tool |

An adapter never carries a rule of its own. If a tool needs something said, it
is said in the source and the adapter points to it. Tool-only settings
(permissions, model choice) live in that tool's own file.

A skill that only a person starts (it writes outside the repository, needs the
person's answers, or is costly or periodic) says so twice: in its frontmatter,
`disable-model-invocation: true`, which `sync.sh` carries into the Claude Code
pointer so the agent cannot start it; and in its description, for tools that
do not read that field. Every other skill describes when it applies ("Use
when ..."), and the agent uses it then.

## Keeping the tools in sync

An agent improving the harness will reach for the file its own tool reads. The
improvement has to land in the source, or the other tools never see it.

| What stops drift | How |
|---|---|
| Nothing to improve in an adapter | `CLAUDE.md` is one import line; skill and role adapters are pointers; rule copies are generated |
| The edit is refused when it is made | `tools/harness/guard.sh` denies a write to a generated file and names the source (tools with hooks) |
| The edit cannot be merged | `tools/harness/sync.sh --check`, part of `make ci` and CI, fails when a generated file differs from its source; `check.sh` fails when `CLAUDE.md` holds more than the import, or a `GEMINI.md` or Copilot instructions file appears |

So: change `AGENTS.md`, `docs/process/`, `.agents/skills/` or `.agents/roles/`,
run `make sync`, commit the source and the regenerated copies together.

## Which tools

`make tools` shows which tools the repository is set up for; `make tools
TOOLS=claude` (or a comma-separated list) keeps those and removes the adapter
files of the others. This repository keeps all three: contributors bring
whichever assistant they use. A contributor never removes another tool's files
in a pull request.

## Budgets

Every always-loaded line is paid for in every session, and instructions past
what a model can hold are followed less, not more.

- `AGENTS.md`: at most 200 lines (`tools/harness/check.sh` enforces it). It
  holds what an agent cannot find by reading the repository: commands, the
  non-standard rules, the boundaries, the index of what to read when.
- A rule in `docs/process/`: about 100 lines, read on demand.
- A skill's `SKILL.md`: under 500 lines; longer material goes in files beside it.
- Prefer a check to a sentence. When a rule can be enforced by a test, a lint
  rule, a hook or CI, add that, make its failure message say how to fix it,
  and reduce the prose to one line.

## Adding or changing a rule

1. A recurring correction, a repeated instruction or an incident is the
   trigger. One occurrence is an anecdote.
2. Put it in the most specific existing file. A new file only for a new subject.
3. A team convention goes in the committed files. A personal preference stays
   in personal tool settings.
4. Renaming a path a rule, skill or hook names is updated in the same PR.
5. The maintainer approves changes to `AGENTS.md`, `docs/process/` and
   guards (`CODEOWNERS`); an agent proposes. A student pull request does not
   mix a harness change with a code change.
6. A new part of the harness gets a card in `docs/harness-map.html`;
   `tools/tests/test-harness-map.sh` fails until it has one.

## Periodic review

Run the `harness-review` skill every few months and after a major model
release. It looks for: rules that compensate for a limitation newer models no
longer have (remove one, watch a few tasks, keep it out if nothing regresses);
duplicated or contradictory text; always-on growth; rules that code or checks
now enforce; stale paths.

## Local settings

Machine-local tool settings (each tool has a local, uncommitted settings file) are
not committed. A local allow-list that auto-approves what a committed guard
forbids defeats the guard: review them with the same skill.
