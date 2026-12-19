# Change Summary

**Date:** 2026-12-19  
**From:** RATTLE-REMOTE-BUILD-001  
**To:** RATTLE-REMOTE-BUILD-002  
**Scope:** Mandatory workflow corrections and smoke-test qualification

---

## A. Workflow Corrections (`.github/workflows/antt-build.yml`)

| # | Correction | Before (RATTLE-REMOTE-BUILD-001) | After (RATTLE-REMOTE-BUILD-002) |
|---|------------|----------------------------------|----------------------------------|
| 1 | Commit verification | Not explicitly verified from within checked-out repo | `git rev-parse HEAD` run from within `rattle-repo/` |
| 2 | Package/binary names | `antt-cli` → `antt` (incorrect) | `antt` → `antt`, `antt-core` → `antt-core` (correct); `antt-cli` documented as library only |
| 3 | Locked dependencies | No `--locked` flag | `--locked` added to `cargo build` |
| 4 | Build prerequisites | Not verified | Explicit step checks `rustc`, `cargo`, `gcc`, `ld` |
| 5 | Configurable inputs | `workflow_dispatch` inputs for commit/toolchain/timeout | Removed; all values hardcoded and pinned |
| 6 | Job timeout | Configurable via input | Fixed `timeout-minutes: 120` |
| 7 | Concurrency | Not configured | `concurrency: group: antt-build, cancel-in-progress: false` |
| 8 | Checkout credentials | Default (`persist-credentials: true`) | `persist-credentials: false` |
| 9 | Toolchain installation | Third-party `actions-rs/toolchain` action | Direct `rustup toolchain install` via runner's rustup |
| 10 | Build exit status | Not explicitly preserved | `PIPESTATUS[0]` checked; diagnostics retained on failure |
| 11 | Resource measurements | Pre/post memory subtraction | `/usr/bin/time -v` for wall-clock, user CPU, system CPU, peak RSS |
| 12 | Runner resources | Hardcoded in manifest | Actual values recorded from `uname`, `nproc`, `/proc/meminfo`, `df` |

---

## B. Smoke-Test Harness Corrections

| Aspect | Before | After |
|--------|--------|-------|
| Tests qualified | T01-T08 | T01 and T02 only |
| Exit code handling | `antt check FILE \|\| true` (masks failures) | Real exit codes captured via `$?`; `|| true` only for T02 to capture then evaluate |
| T01 rejection | Not explicitly failed | `exit 1` if T01 exit ≠ 0 |
| T02 acceptance | Not explicitly failed | `exit 1` if T02 exit = 0 |
| T02 infrastructure failure | Not distinguished | Exit 2 and 3 explicitly checked and fail qualification |
| Test file source | Base64-encoded inline in workflow | Actual checked-in files copied from `/github/workspace/tests/` |
| Project configuration | Not created | `antt-project.json` with `native-extensions: ["nat"]` and `mounts` |
| Per-test timeout | None | `timeout 60` on each `antt check` |
| Diagnostics | Not preserved | Full `antt check` output saved to `/tmp/t01-diagnostics.txt` and `/tmp/t02-diagnostics.txt` |
| Kernel soundness claim | Implied | Explicitly disclaimed |

---

## C. Artifact Corrections

| Aspect | Before | After |
|--------|--------|-------|
| Packaged contents | Binaries + library + manifest | Binaries + library + license/notice files + manifest |
| Standard library path | Potentially nested | Verified: `cp -rL lib` preserves structure, avoids nesting |
| Metadata recorded | Basic | Full: commit, lockfile SHA, rustc/cargo versions, target, flags, arch, ldd, runtime resources, file-level SHA-256, smoke outcomes, resource consumption |
| Artifact on test failure | Uploaded regardless | Not uploaded if T01 or T02 fails |
| Failure diagnostics | Not separated | Build diagnostics and smoke-test diagnostics uploaded as separate artifacts |
| Original failure masking | Possible | No additional missing-log error; diagnostics uploaded alongside |

---

## D. Corrected Test Files (T06 and T08)

| Test | Issue in RATTLE-REMOTE-BUILD-001 | Correction in RATTLE-REMOTE-BUILD-002 |
|------|----------------------------------|---------------------------------------|
| T06 | Theorem changes between incorrect/corrected files (100 → 120) | Both files have identical theorem `Id ℕᴺ (5 *ᴺ 4 *ᴺ 3 *ᴺ 2 *ᴺ 1) 120`; only proof body changes (`?` → `refl`) |
| T08 | Hole appears in proposition (`Id ℕᴺ (3 +ᴺ 4) ?`) rather than proof body | Hole exclusively in proof body: `two-plus-two = ?` with complete valid proposition `Id ℕᴺ (2 +ᴺ 2) 4` |

---

## E. Repository Structure

```
AnTT-Sandbox/
├── README.md
├── UPSTREAM_PROVENANCE.md
├── CHANGE_SUMMARY.md
├── STATIC_VALIDATION_REPORT.md
├── SMOKE_TEST_QUALIFICATION.md
├── REMAINING_RISKS.md
├── antt-project.json
├── .github/workflows/antt-build.yml
├── tests/
│   ├── T01_ValidArithmetic.antt
│   ├── T02_InvalidProposition.antt
│   ├── T06_IncorrectProof.antt
│   ├── T06_CorrectedProof.antt
│   ├── T08_ProofHoles.antt
│   └── (T03-T05, T07 available from RATTLE-REMOTE-BUILD-001)
└── tools/
    └── run-smoke-tests.sh
```

---

## F. Disposition

**REMOTE_SMOKE_BUILD_READY_FOR_AUTHORIZATION** — All mandatory workflow defects resolved. Ready for sandbox repository creation and one bounded remote build attempt.