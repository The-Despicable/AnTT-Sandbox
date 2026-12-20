# AnTT Sandbox

Unofficial, independent build-and-qualification harness for the AnTT proof assistant from
https://github.com/anthropics/rattle. It compiles AnTT from a pinned upstream commit, runs a
manifest-driven smoke suite, packages the resulting binaries, and verifies the packaged artifact
on a fresh runner. AnTT is a research preview with documented soundness holes: passing these
tests qualifies a build; it does **not** establish kernel soundness and is not a production
verification service.

## Upstream pin

- Repository: https://github.com/anthropics/rattle
- Commit: `3237c1496bb7566637d2bacf51c67d8c984d4e56`
- Toolchain: `nightly-2026-08-15`
- Cargo.lock SHA-256: `c8c347f6a3fadb2ff47ae90d5407c86db8d345a13157a2f02df9d7765ea49447`

See `UPSTREAM_PROVENANCE.md`. The pin is not changed by this repository.

## Layout

```
README.md
SECURITY_NOTES.md
UPSTREAM_PROVENANCE.md
antt-project.json                  # single source of truth for the smoke project
tests/
  manifest.json                    # test ids, files, expected outcomes, rationale
  Lib.antt                         # declares every test module
  T01_ValidArithmetic.antt
  T02_InvalidProposition.antt
  T03_PathSymmetry.antt
  T04_NativePower.antt
  T05_TypeMismatch.antt
  T06_UnresolvedName.antt
  T07_MissingArgument.antt
  T08_MalformedModule.antt
  T09_HoleProof.antt
  T10_AxiomUndeclared.antt
tools/
  run-smoke-tests.sh               # canonical harness (manifest-driven)
  validate-results.sh              # strict results-file validator
.github/workflows/
  antt-build.yml                   # build + artifact verification
  lint.yml                         # actionlint + shellcheck only
```

## Dispatching

`antt-build.yml` has a single `workflow_dispatch` trigger. Run it from the Actions tab.
Optional input `musl` (default `false`) experiments with a musl target build; upstream's own
bootstrap uses a patched mimalloc for a fully static image, which this harness does not
replicate, so that path is unverified.

The workflow has two jobs:

1. `build`: verifies upstream identifiers and mandatory attribution, installs the pinned
   toolchain, builds only `antt` and `antt-core`, runs the smoke suite, packages a tarball with
   a generated `QUALIFICATION_REPORT.md`, and uploads it. The job fails unless qualification
   passed.
2. `verify-artifact`: on a fresh runner, downloads the artifact, checks its SHA-256, asserts the
   extracted layout, verifies file-level hashes, and re-runs the same harness against the
   extracted binaries and library. The workflow is green only if this job passes.

`lint.yml` runs on push and pull request and never builds AnTT.

## Artifact contents

`antt-build-artifact` contains `bin/antt`, `bin/antt-core`, the dereferenced `lib/` standard
library (at `lib/`, never `lib/lib/`), upstream `LICENSE`, `NOTICE` and `antt/NOTICE.md`, a
generated `BUILD_MANIFEST.txt`, `file-hashes.txt`, `QUALIFICATION_REPORT.md`, and the machine
and human readable smoke results. A SHA-256 of the tarball is uploaded alongside it.

## Build profile

The build uses a **non-default Cargo profile**: `lto=false`, `codegen-units=4`, `debug=0`,
with `CARGO_BUILD_JOBS` set to the runner's CPU count. This is recorded in the manifest; it is
chosen for runner memory and disk limits, not as an upstream-supported verified configuration.

## Observed evidence

A prior single-job revision of the workflow was observed in run `50509355617`: build wall clock
`7:39.54`, peak RSS `6,502,012 KB`, T01 exit `0`, T02 exit `1`. Those figures describe that
revision only, not the current two-job workflow.

## License

This repository does not yet contain its own LICENSE or NOTICE file; that decision is pending
owner review. Upstream attribution files are packaged in every artifact.
