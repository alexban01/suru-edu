# Fit gate — place the change before building it

Applies to every request to add a feature, fix a bug or write new code,
**before the first file is written**. A change that quietly departs from the
design, or re-implements a job the project already has one mechanism for, is
a defect even when the code is correct, and it is graded as one.

## 1. Classify

Load enough to place the change: `ARCHITECTURE.md`, the `README.md` and
`docs/` of the tier it touches, and the scoped rule for the file type. Then
classify it as exactly one of:

| Class | Meaning | Action |
|---|---|---|
| **FITS** | Repairs or implements an existing pattern as documented: a defect in a driver stage, a pipeline, a script | Proceed; name the pattern |
| **EXTENDS** | Adds a new instance through an established extension point: a Sigma rule, a Suricata rule in the SURU SID block, a Zeek script, a Logstash pipeline per `tier3-core/docs/extending.md`, an OPNsense stage that mirrors its pfSense counterpart | Proceed under that area's contract |
| **DEVIATES** | A new tier, service, mechanism or dependency; a second implementation of an existing job; policy in Tier 1; a rename of a path, variable, container or index that is not itself the fix; a fit that cannot be determined | **Stop and ask before writing anything** |

When unsure between EXTENDS and DEVIATES, choose DEVIATES.

State the result in one line with the work:

> Fit check: **FITS** — repairs the OPNsense Unbound stage in
> `tier1-perimeter/scripts/platforms/opnsense.sh`; mirrors the pfSense stage.

An unstated classification is a skipped gate.

## 2. Reuse first

Before writing a helper, script or mechanism, search for the existing
implementation of that job and say what you searched. The anchors are in
`ARCHITECTURE.md` ("One way to do it"); `tier1-perimeter/scripts/lib/` holds
the shared shell libraries. If one exists, call or fix it in place.

## 3. The deviation question

A DEVIATES is a decision for a person, never delivered as a finished change.
The question contains:

1. What the documents say, cited (file and heading, or file and name).
2. What the request needs that they do not cover or contradict.
3. Two or three options with a recommendation, including "extend the existing
   mechanism" and "do not do it" where viable.
4. What each option implies: a breaking change, a new dependency, documents
   to update, other tiers affected.

Asking and ending the turn is the deliverable for that turn. A deviation the
person wants to pursue goes to the maintainer as an issue first
(`CONTRIBUTING.md`: open an issue or discussion before large work).

## 4. What does not trigger a question

A routine fix inside an existing pattern, a documentation correction, content
added through an extension point: state FITS or EXTENDS and proceed.

## 5. Drift found along the way

An existing duplicate, a leftover from a superseded design or an undocumented
deviation is a finding (`issue-tracking.md`). Do not consolidate on your own.
