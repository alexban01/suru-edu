# Neutral authoring — describe the system, not the environment or the session

Applies to everything written into a durable artifact: PR and issue text,
commit messages, documents, skills, code comments, user-facing strings.

## 1. No environment identifiers

The environment the work is done against is one of many. Never write into a
committed or posted artifact:

- a deployment's domain or hostnames, or names observed on its network;
- IP and MAC addresses, SSH targets, usernames;
- personal names of the people involved (a byline, an issue body, a code
  comment): the role is the identifier — "the maintainer", "the reviewer";
- customer or tenant names.

Use documentation values instead: RFC 5737 addresses (`192.0.2.0/24`,
`198.51.100.0/24`, `203.0.113.0/24`), `example.com` and `*.example` names, role
descriptions ("the staging host"). A claim keeps its substance without the
identifier: "the test device sent 313 queries in one day".

Identifiers may appear in the live session with the person. Git author
metadata is not an authored artifact.

## 2. No process narrative

A durable artifact states the fact or the reason directly. It does not say
"the reviewer asked", "as agreed", "in this session", "per the decision
above". Tooling files (`AGENTS.md`, `docs/process/`, skills, roles) may discuss
process, because process is their subject.

## 3. No history in current-state text

`ARCHITECTURE.md`, area documents and rules describe what is true now. No
"previously", "we changed", "as of <date>". History lives in git and in closed
closed issues and pull requests.

## 4. Before committing or posting

Sweep the diff, the pull request body and every pasted log or screenshot
for: public addresses, a lab's own private addresses (`10.`, `172.16–31.`,
`192.168.` naming a specific host), MAC patterns, `user@host` strings, real
hostnames and domains, certificate subjects, personal names, and narrative
phrases.

Private ranges as *ranges* are configuration, not identifiers: `HOME_NET`,
an RFC 1918 suppression list or a documented lab default stay as they are.
Detection content names the indicators it detects (a DoH endpoint, a known
bad domain): those are the rule's subject, not the author's environment.
