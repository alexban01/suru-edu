---
description: Container images and Compose files — pinning, privilege, secrets.
globs: "**/Dockerfile*, **/*.Dockerfile, **/compose*.yaml, **/compose*.yml, **/docker-compose*.yml, **/docker-compose*.yaml, **/.dockerignore"
---

- Pin base images to a version, and to a digest for releases; never `latest`.
- Run as a non-root user; drop all capabilities and add back only what is needed; `no-new-privileges`; read-only root filesystem where the service allows.
- Never mount the container runtime socket into a container.
- No secrets in an image layer, a build argument or a committed environment file; use build secrets and runtime secrets.
- Multi-stage builds; copy only what runs; a `.dockerignore` keeps the context small and keeps `.git` and local env files out.
- Every service has a healthcheck, a restart policy, resource limits, bounded logs, explicit networks and named volumes.
- Publish only the ports that must be reachable, bound to the narrowest address.
- CI scans the repository (Trivy, Semgrep); a HIGH or CRITICAL finding with a fix fails. Fix it by updating the base image or the package. Never add an ignore entry to pass: accepting a finding is the maintainer's decision.
- Names: containers `suru.t<N>.*`; networks, volumes and hostnames `suru-t<N>-*`. A compose file lives in its tier's directory beside the service it runs.
- Verify: `hadolint <Dockerfile>`, `docker compose -f <file> config -q`; then `make verify`. CI's Trivy and Semgrep `p/dockerfile` scans must stay green.
