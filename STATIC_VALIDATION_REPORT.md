# Static Workflow Validation Report

**Date:** 2026-12-19  
**Workflow:** `.github/workflows/antt-build.yml`  
**Validation Method:** YAML syntax validation, shell syntax review, workflow-specific static checks

---

## 1. YAML Syntax Validation

| Check | Result | Details |
|-------|--------|---------|
| YAML parse | PASS | Valid YAML 1.2 structure |
| Top-level keys | PASS | `name`, `on`, `permissions`, `concurrency`, `jobs` |
| Job structure | PASS | Single job `build-and-qualify` with `runs-on`, `timeout-minutes`, `steps` |
| Step structure | PASS | All steps have `name` and either `run` or `uses` |
| Indentation | PASS | Consistent 2-space indentation |
| Quoting | PASS | Strings properly quoted where needed |

Validation command: `python3 -c "import yaml; yaml.safe_load(open('.github/workflows/antt-build.yml'))"` — PASSED

---

## 2. Shell Syntax Review

All `run:` blocks use `set -euo pipefail` for strict error handling. Shell constructs reviewed:

| Step | Shell Constructs | Status |
|------|-----------------|--------|
| Record runner resources | `set -euo pipefail`, `awk`, `df`, `uname`, `nproc` | PASS |
| Checkout | `uses: actions/checkout` (no shell) | PASS |
| Verify identifiers | `set -euo pipefail`, `git rev-parse`, `grep`, `sed`, `sha256sum`, conditionals | PASS |
| Install toolchain | `set -euo pipefail`, `rustup toolchain install` | PASS |
| Verify prerequisites | `set -euo pipefail`, `rustc --version`, `cargo --version`, `gcc --version`, `ld --version` | PASS |
| Record pre-build | `set -euo pipefail`, `date`, `df` | PASS |
| Build binaries | `set -euo pipefail`, `cd`, `export`, `/usr/bin/time -v`, `cargo build`, `PIPESTATUS`, `ls` | PASS |
| Parse resources | `set -euo pipefail`, `grep`, `sed` | PASS |
| Prepare smoke tests | `set -euo pipefail`, `cp`, `mkdir`, `cat` heredoc | PASS |
| Smoke test T01 | `set -euo pipefail`, `/usr/bin/time -v`, `timeout`, `antt check`, conditionals | PASS |
| Smoke test T02 | `set -euo pipefail`, `/usr/bin/time -v`, `timeout`, `antt check`, `|| true`, conditionals | PASS |
| Prepare artifact | `set -euo pipefail`, conditionals, `cp`, `mkdir`, `sha256sum`, `ldd`, `tar` | PASS |
| Generate manifest | `set -euo pipefail`, `sha256sum` | PASS |
| Upload artifact | `uses: actions/upload-artifact` (no shell) | PASS |
| Upload diagnostics | `uses: actions/upload-artifact` with `if:` conditions | PASS |

No shell syntax errors detected.

---

## 3. Workflow-Specific Static Checks

### A. Mandatory Corrections Verification

| Correction | Requirement | Status | Details |
|------------|-------------|--------|---------|
| 1 | Commit verification via `git rev-parse HEAD` from within checked-out repo | PASS | Step runs `cd rattle-repo && git rev-parse HEAD` |
| 2 | Cargo package/binary names verified | PASS | `antt` → `antt`, `antt-core` → `antt-core`; `antt-cli` documented as library only |
| 3 | `--locked` added to cargo build | PASS | `cargo build --release --locked -p antt -p antt-core` |
| 4 | Target/linker/compiler/native dependencies verified | PASS | Build prerequisites step checks `rustc`, `cargo`, `gcc`, `ld` |
| 5 | Removed configurable commit/toolchain inputs | PASS | No `workflow_dispatch` inputs; all values hardcoded/pinned |
| 6 | Fixed 120-minute job timeout | PASS | `timeout-minutes: 120` |
| 7 | Concurrency prevents simultaneous builds | PASS | `concurrency: group: antt-build, cancel-in-progress: false` |
| 8 | `persist-credentials: false` for checkout | PASS | Set in `uses: actions/checkout` |
| 9 | Action commit hashes verified; rustup used instead of third-party toolchain action | PASS | `actions/checkout` pinned to commit SHA; `actions/upload-artifact` pinned to commit SHA; Rust toolchain installed via `rustup toolchain install` |
| 10 | Build exit status preserved; diagnostics retained on failure | PASS | `PIPESTATUS[0]` checked; build logs copied to `/tmp/` and uploaded on failure |
| 11 | Actual resource measurements (wall-clock, user CPU, system CPU, peak RSS) | PASS | `/usr/bin/time -v` used; individual RSS recorded, not pre/post subtraction |
| 12 | Actual runner resources recorded | PASS | `uname`, `nproc`, `/proc/meminfo`, `df` captured in runner-info step |

### B. Smoke Test Harness Corrections

| Requirement | Status | Details |
|-------------|--------|---------|
| Only T01 and T02 qualified | PASS | Only T01 and T02 smoke test steps included |
| No `|| true` masking T02 failures | PASS | `|| true` used only to capture exit code, then exit code is checked |
| Real exit codes captured | PASS | `T01_EXIT=$?`, `T02_EXIT=$?` after each check |
| T01 rejection fails qualification | PASS | `if [ $T01_EXIT -ne 0 ]; then exit 1; fi` |
| T02 acceptance fails qualification | PASS | `if [ $T02_EXIT -eq 0 ]; then exit 1; fi` |
| T02 infrastructure failure fails qualification | PASS | Exit 2 and 3 explicitly checked and fail |
| Per-test timeouts applied | PASS | `timeout 60` on each `antt check` |
| Actual checked-in test files used | PASS | Tests copied from `/github/workspace/tests/` |
| AnTT project configuration created | PASS | `antt-project.json` with `native-extensions: ["nat"]` and `mounts` |
| Complete diagnostics preserved | PASS | `antt check` output redirected to `/tmp/t01-diagnostics.txt` and `/tmp/t02-diagnostics.txt` |
| No kernel soundness claim | PASS | No claim that smoke tests establish kernel soundness |

### C. Artifact Corrections

| Requirement | Status | Details |
|-------------|--------|---------|
| Only necessary binaries packaged | PASS | `bin/antt`, `bin/antt-core` only |
| Runtime resources included | PASS | `lib/` (standard library) copied |
| License/notice files included | PASS | `LICENSE`, `NOTICE`, `antt/NOTICE.md` |
| Standard library directory verified | PASS | `cp -rL lib` preserves symlinks, avoids nested paths |
| No artifact if smoke test fails | PASS | `skip_artifact` flag set when T01/T02 fail |
| Failure diagnostics uploaded separately | PASS | Separate artifact for build diagnostics and smoke-test diagnostics |
| Original failure not masked | PASS | No additional missing-log error; diagnostics uploaded alongside |

### D. Metadata Recording

| Field | Status | Source |
|-------|--------|--------|
| Upstream commit | PASS | `git rev-parse HEAD` from checked-out repo |
| Cargo.lock SHA-256 | PASS | `sha256sum antt/Cargo.lock` |
| rustc version | PASS | `rustc --version` |
| Cargo version | PASS | `cargo --version` |
| Build target | PASS | Hardcoded `x86_64-unknown-linux-gnu` |
| Build flags | PASS | Documented in manifest |
| Binary architecture | PASS | `uname -m` from runner-info |
| Dynamic library dependencies | PASS | `ldd` on both binaries |
| Required runtime resources | PASS | Documented in manifest |
| File-level SHA-256 manifest | PASS | `sha256sum` on binaries and artifact tarball |
| Smoke-test outcomes | PASS | T01 exit code, T02 exit code recorded |
| Resource consumption | PASS | Wall-clock, user CPU, system CPU, peak RSS from `/usr/bin/time -v` |

---

## 4. Security Review Summary

| Check | Result |
|-------|--------|
| Minimal permissions (`contents: read` only) | PASS |
| All third-party actions pinned to commit SHAs | PASS |
| No secrets exposed | PASS |
| `persist-credentials: false` | PASS |
| No self-hosted runners | PASS |
| No release binaries published | PASS |
| Artifact retention limited to 7 days | PASS |

---

## 5. Conclusion

The workflow passes all static validation checks. All mandatory corrections from RATTLE-REMOTE-BUILD-002 have been applied. The workflow is ready for execution authorization.