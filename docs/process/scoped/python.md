---
description: Python source — typing, errors, dependencies, tests.
globs: "**/*.py, pyproject.toml, requirements*.txt"
---

- Follow the formatter and linter the project configures (`pyproject.toml`); do not hand-format against them.
- Type-annotate public functions. No bare `except:`; catch the narrowest exception and never swallow one silently.
- No mutable default arguments; no work at import time; paths through `pathlib`.
- Subprocesses take an argument list, never `shell=True` with interpolated input. Parse untrusted data with a safe loader (`yaml.safe_load`, `json`), never `pickle` or `eval`.
- A new dependency is a decision to ask about first; pin it in the lock file the project uses.
- Secrets come from the environment or a secret store, never from source or a committed file.
- Every behaviour change has a test that fails without it. Tests need no network and no real credentials.
- Verify: `ruff check .`, the type checker if configured, `pytest -q`; then `make verify`.
