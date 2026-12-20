# AnTT Sandbox

Build-and-qualification harness for the AnTT proof assistant from anthropics/rattle.

This is an unofficial, independent evaluation. AnTT is a research preview with documented
soundness holes. This repository qualifies a build; it does not establish soundness.

## Upstream pin

- Repository: https://github.com/anthropics/rattle
- Commit: `3237c1496bb7566637d2bacf51c67d8c984d4e56`
- Toolchain: `nightly-2026-08-15`
- Cargo.lock SHA-256: `c8c347f6a3fadb2ff47ae90d5407c86db8d345a13157a2f02df9d7765ea49447`

The pin is verified in the workflow and is not changed by this repository. See
`UPSTREAM_PROVENANCE.md`.

## File tree

```
README.md
SECURITY_NOTES.md
UPSTREAM_PROVENANCE.md
antt-project.json
tests/
  Lib.antt
  manifest.json
  T01_ValidArithmetic.antt
  T01_Determinism.antt
  T02_InvalidProposition.antt
  T02_Cache.antt
  T03_PathSymmetry.antt
  T04_NativePower.antt
  T05_TypeMismatch.antt
  T06_UnresolvedName.antt
  T07_MissingArgument.antt
  T08_MalformedModule.antt
  T09_HoleProof.antt
  T09_HoleProofDev.antt
  T10_AxiomUndeclared.antt
tools/
  run-smoke-tests.sh
  validate-results.sh
  selftest/
    harness.sh
    validator.sh
.github/workflows/
  antt-build.yml
  lint.yml
```

## Dispatching

`antt-build.yml` has a single `workflow_dispatch` trigger. It has two jobs:

1. `build` verifies upstream identifiers and mandatory attribution, installs the pinned
   toolchain, builds only `antt` and `antt-core`, runs the smoke suite, packages a tarball, and
   uploads it. A final gate fails the job unless qualification passed.
2. `verify-artifact` runs on a fresh runner, downloads the artifact, checks its checksum,
   asserts the extracted layout and file hashes, and re-runs the same harness against the
   extracted binaries and library. The workflow is green only if this job passes.

The optional `musl` input is experimental and defaults to false. `lint.yml` runs on push and
pull request; it runs actionlint, shellcheck and the two self-tests and never builds AnTT.

## What the artifact is

A glibc build on Ubuntu 24.04 (x86_64). It is not verified to run on other distributions. The
musl option is experimental and unverified.

The artifact contains `bin/antt`, `bin/antt-core`, the dereferenced standard library at
`lib/` (never `lib/lib/`), upstream `LICENSE`, `NOTICE` and `antt/NOTICE.md`, plus
`BUILD_MANIFEST.txt`, `file-hashes.txt`, `QUALIFICATION_REPORT.md`, `SMOKE_RESULTS.txt` and
`SMOKE_SUMMARY.txt`.

## Integrity

antt-build-artifact.sha256 is shipped inside the same artifact. It detects corruption in
transit. It is not proof of origin.

## Build profile

Built with lto=false, codegen-units=4, debug=0, which differs from upstream's default release
profile.

## Exit-code assumptions

The harness assumes the following contract for `antt check`:

- `0` = accepted
- `1` = rejected
- anything else = infrastructure failure (including `124` timeout and `137` killed)

Verified against upstream `antt/docs/primer.md`, section 2.5 ("The exit status 0, 1, 2, 3"),
and `antt/crates/antt-cli/src/lib.rs` (exit-status documentation in the CLI help).

The harness itself exits `0` when every planned run passed, `1` for a semantic failure, `2` for
an infrastructure failure, and `3` for usage, setup or manifest error.

## Test manifest

`tests/manifest.json` drives the harness. Fields:

- `id`: uppercase test id matching `[A-Z][A-Z0-9_]*`; must be unique
- `file`: `.antt` file name in `tests/`; every `.antt` except `Lib.antt` must be listed once
- `expected`: `accept`, `reject` or `known_accept`
- `error_class`: optional expected error kind to match in the diagnostic
- `msg_contains`: optional literal string that must appear in the diagnostic
- `flags`: optional list of simple command-line flags, e.g. `["--allow-holes"]`
- `runs`: number of executions (1–5)
- `shared_cache`: when true, all runs share one `ANTT_CACHE_DIR`
- `allowed_exits`: permitted exit codes (reject tests may not allow `0`; accept tests allow
  exactly `[0]`)
- `known_issue`: required only for `known_accept`; pointer to upstream documentation
- `rationale`: required source or reason for the expected verdict

`known_accept` pins a documented upstream hole: it passes while the doc still describes the
hole as accepted, and flips to a semantic failure if the tool ever rejects it, signalling that
the manifest needs updating.

## What passing means

Passing means the pinned build produced a binary that gave the expected verdicts on the listed
tests. It does not establish kernel soundness.
