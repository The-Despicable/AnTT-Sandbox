# AnTT Sandbox

Standalone AI-assisted formal verification sandbox for Anthropic's AnTT proof assistant.

## Repository Purpose

Independent technology evaluation of the AnTT proof assistant from the Rattle repository
(https://github.com/anthropics/rattle). This repository contains a GitHub Actions workflow
for building AnTT from source, running bounded smoke tests, and producing a portable artifact.

This repository is entirely independent of Chimera Rebirth. No Chimera files, private
research, personal filesystem paths, credentials, or internal project context are included.

## Upstream Source

- Repository: https://github.com/anthropics/rattle
- Commit: 3237c1496bb7566637d2bacf51c67d8c984d4e56
- Branch: main
- Toolchain: nightly-2026-08-15
- Cargo.lock SHA-256: c8c347f6a3fadb2ff47ae90d5407c86db8d345a13157a2f02df9d7765ea49447

See `UPSTREAM_PROVENANCE.md` for full provenance details.

## Structure

```
README.md
.github/workflows/antt-build.yml
tests/T01_ValidArithmetic.antt
tests/T02_InvalidProposition.antt
antt-project.json
UPSTREAM_PROVENANCE.md
```

## Smoke Tests

- **T01**: Valid arithmetic identity (`2 + 2 = 4`) — expected to be accepted
- **T02**: Invalid arithmetic proposition (`2 + 2 = 5`) — expected to be rejected

These are qualification tests only. They do not establish kernel soundness.

## License

Apache License 2.0. See upstream repository for full license and NOTICE files.