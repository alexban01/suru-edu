---
description: Infrastructure as code (Terraform, OpenTofu) — state, pinning, blast radius.
globs: "**/*.tf, **/*.tfvars, **/*.hcl"
---

- Never read, edit or commit state (`*.tfstate`), plans or `.terraform/`; never put a secret in a `.tfvars` file or a default.
- Pin provider and module versions; a module from a registry or git is pinned to a version or commit.
- Variables have a type and a description; outputs that carry secrets are `sensitive`.
- Least privilege by default: no `0.0.0.0/0` ingress, no wildcard IAM action or resource, encryption on, public access off, unless the change says why.
- An agent runs `fmt` and `validate` only. `plan` against a real backend, `apply`, `destroy`, `import` and state commands are run by a person.
- A change that replaces or destroys a resource is called out in the PR, with the plan excerpt a person produced.
- No hard-coded account ids, regions or addresses in modules; values come from variables per environment.
- Verify: `terraform fmt -check -recursive` and `terraform validate` in each root; then `make verify`.
