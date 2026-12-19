# Smoke Test Qualification Specification

**Date:** 2026-12-19  
**Scope:** First remote execution qualifies only T01 and T02  
**Purpose:** Gate the initial AnTT build for correctness before further testing

---

## 1. Qualification Tests

| Test | File | Description | Expected Exit | Failure Meaning |
|------|------|-------------|---------------|-----------------|
| T01 | `tests/T01_ValidArithmetic.antt` | Valid arithmetic identity `2 + 2 = 4` | 0 (accepted) | Build or toolchain fundamentally broken |
| T02 | `tests/T02_InvalidProposition.antt` | Invalid arithmetic proposition `2 + 2 = 5` | 1 (refused, TypeMismatch) | Kernel accepting false statements (unsound) |

---

## 2. Test File Contents

### T01 — Valid Arithmetic Identity

```antt
from Prim.Native.Nat use ℕ as ℕᴺ, zero as zeroᴺ, suc as sucᴺ, ◌+◌ as ◌+ᴺ◌
from std.Path use refl, ◌≡◌

abbrev two-plus-two : Id ℕᴺ (2 +ᴺ 2) 4
two-plus-two = refl
```

**Expected behavior:** Native computation reduces `2 +ᴺ 2` to `4`. Kernel checks `refl` against computed normal form `Id ℕᴺ 4 4`. Accepted with exit 0.

**Verification obligation:** Confirms the `antt` binary can parse, elaborate, and kernel-check a valid proof using native arithmetic.

### T02 — Invalid Arithmetic Proposition

```antt
from Prim.Native.Nat use ℕ as ℕᴺ, zero as zeroᴺ, suc as sucᴺ, ◌+◌ as ◌+ᴺ◌
from std.Path use refl, ◌≡◌

abbrev two-plus-two-is-five : Id ℕᴺ (2 +ᴺ 2) 5
two-plus-two-is-five = refl
```

**Expected behavior:** Native computation reduces `2 +ᴺ 2` to `4`. Kernel compares `Id ℕᴺ 4 4` against claimed `Id ℕᴺ (2 +ᴺ 2) 5`. TypeMismatch error. Refused with exit 1.

**Verification obligation:** Confirms the kernel rejects semantically false arithmetic propositions. Distinguishes semantic rejection from syntax, import, configuration, timeout, or infrastructure failure.

---

## 3. Qualification Criteria

The qualification PASSES if and only if ALL of the following hold:

| Criterion | Check | Pass Condition |
|-----------|-------|----------------|
| C1 | T01 exit code | Equals 0 (accepted) |
| C2 | T02 exit code | Equals 1 (refused) |
| C3 | T02 error type | TypeMismatch (semantic rejection), NOT Parse/Scope/ResourceLimit |
| C4 | T01 time limit | Completes within 60 seconds |
| C5 | T02 time limit | Completes within 60 seconds |
| C6 | No `|| true` masking | Real exit codes captured and evaluated |

The qualification FAILS if ANY of the following hold:

| Failure Condition | Meaning |
|-------------------|---------|
| T01 rejected (exit ≠ 0) | Valid proof rejected — build or toolchain broken |
| T02 accepted (exit = 0) | Invalid proof accepted — kernel unsound |
| T02 exit code 2 | Infrastructure failure (usage, unreadable file) |
| T02 exit code 3 | Resource limit or internal bug |
| Either test exceeds 60 seconds | Timeout — performance or hang issue |

---

## 4. Execution Environment

| Component | Requirement |
|-----------|-------------|
| `antt` binary | Built from upstream commit `3237c1496...`, toolchain `nightly-2026-08-15` |
| `antt-core` binary | Built alongside `antt` (not used in smoke tests) |
| Standard library | `lib/` directory (std) mounted at `./lib` |
| Native extension | `native-extensions: ["nat"]` enabled in `antt-project.json` |
| Cache | Fresh `ANTT_CACHE_DIR=$(mktemp -d)` for each test |
| Timeout | 60 seconds per test |
| Project config | `antt-project.json` with `mounts: {"std": "./lib"}, "native-extensions": ["nat"]` |

---

## 5. Diagnostics Preservation

On qualification failure, the following are preserved:

| File | Description |
|------|-------------|
| `/tmp/t01-diagnostics.txt` | Full `antt check` output for T01 |
| `/tmp/t02-diagnostics.txt` | Full `antt check` output for T02 |
| `rattle-repo/antt/t01-time.log` | `/usr/bin/time -v` output for T01 |
| `rattle-repo/antt/t02-time.log` | `/usr/bin/time -v` output for T02 |

Diagnostics are uploaded as a separate artifact (`antt-smoke-diagnostics`) when qualification fails. The original failure is not masked by a missing-log error.

---

## 6. What Qualification Does NOT Establish

| Claim | Status | Reason |
|-------|--------|--------|
| Kernel soundness | NOT established | Only two trivial tests; documented soundness limitations exist |
| All AnTT features work | NOT established | Only native arithmetic and basic path equality tested |
| All test files (T03-T08) pass | NOT established | T03-T08 not executed in qualification |
| Production readiness | NOT established | AnTT is research preview, not maintained |

---

## 7. Next Steps After Qualification

If qualification passes:
1. Build artifact is packaged and uploaded (7-day retention)
2. T03-T08 may be executed in subsequent runs
3. Portable artifact available for OpenCode integration

If qualification fails:
1. No artifact is uploaded
2. Build diagnostics and smoke-test diagnostics are uploaded separately
3. Issue must be resolved before re-attempting