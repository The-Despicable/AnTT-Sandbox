# Security Notes

AnTT is a research preview: not maintained, not security audited, with documented soundness
holes. This repository qualifies a build of that tool; it never establishes soundness.

## Upstream warnings and what this repository does

| Upstream warning (source) | Handling here |
|---------------------------|---------------|
| Not audited; do not use for deployment or untrusted code (`antt/README.md`, `rattle/README.md`). | No production use is claimed. Smoke tests are small, local, and derived from upstream docs/tests. |
| `antt check` trusts the fast kernel, serializer, cache, native extensions, third-party crates and the Rust toolchain (`antt/README.md`, "Trusted base"). | The workflow records the pinned toolchain, lockfile hash, action SHAs and build flags; it does not claim more. |
| Stale caches have produced wrong yeses; use a fresh cache folder or `--no-cache` (`antt/docs/overview.md`). | The harness creates a fresh `ANTT_CACHE_DIR` per test (shared only for the explicit cache-regression test) and removes it with a trap. |
| Do not share caches with untrusted jobs (`rattle/docs/THREAT_MODEL.md`). | Cache directories are `mktemp` dirs local to a single job; no cache is uploaded or reused across jobs. |
| Scripts under `tools`/`tests` are for trusted input only (`rattle/docs/THREAT_MODEL.md`). | Only this repository's own manifest and small test files are used; no external input is accepted. |
| Axioms are not proved and must be declared (`antt/docs/primer.md` §1). | Test T10 requires an undeclared axiom to be rejected. |
| Holes are admitted only under `--allow-holes` (`antt/docs/primer.md` §2.2). | Test T09 is checked twice: final mode must reject, development mode may accept but is explicitly not final verification. |
| Tactics, elaborator and kernel have known attacks; recheck important results with `antt-core` and a fresh cache (`antt/README.md`, `antt/docs/overview.md`). | Not done here. `antt-core` is built and packaged for a later independent recheck. |
| Verdicts are vouched only on x86-64 Linux with overflow checks (`antt/docs/overview.md`). | The runner is `ubuntu-24.04` x86-64; the release profile has `overflow-checks = true` from upstream (not overridden). |
| 32-bit counter wraparound can prove false with tens of GiB (`antt/docs/overview.md`). | Not reproduced; large-resource tests are explicitly out of scope. |

## Repository controls

- `workflow_dispatch` only; `permissions: contents: read`; `persist-credentials: false`.
- All third-party actions pinned by full commit SHA.
- No secrets are referenced; no upstream build script receives credentials.
- Results file is strictly validated (`tools/validate-results.sh`) before values reach
  `$GITHUB_OUTPUT`; keys are uppercase allowlisted and `::` sequences are rejected.
- The packaged artifact is re-verified on a fresh runner, including file-level hashes.
