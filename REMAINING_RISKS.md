# Remaining Execution Risks

**Date:** 2026-12-19  
**Scope:** Remote AnTT build and smoke test qualification

---

## 1. Build Risks

| Risk | Probability | Impact | Mitigation |
|------|-------------|--------|------------|
| Build exceeds 120-minute timeout | Low | Workflow fails, no artifact | Build estimated 15-60 min on 4 vCPU / 16 GB runner; timeout set generously |
| Disk space exhaustion (14 GB SSD) | Low | Build fails | `debug=0`, `lto=false` reduce disk usage; target dir cleaned after build |
| `crates.io` unavailable | Medium | Build fails (cannot download dependencies) | No retry (per requirements); must re-attempt manually |
| `nightly-2026-08-15` toolchain unavailable | Low | Build fails | Pinned toolchain; `rustup` handles download from static.rust-lang.org |
| Build OOM (4-5 GB peak on 16 GB runner) | Low | Runner OOM kill | 16 GB RAM provides ~3x margin over estimated 4-5 GB peak |
| `cargo build --locked` fails due to lockfile mismatch | Low | Build fails | Cargo.lock verified by SHA-256 before build; `--locked` ensures exact versions |

## 2. Smoke Test Risks

| Risk | Probability | Impact | Mitigation |
|------|-------------|--------|------------|
| T01 rejected (valid proof refused) | Low | Qualification fails | Indicates build/toolchain issue; diagnostics preserved |
| T02 accepted (invalid proof accepted) | Very Low | Qualification fails | Would indicate kernel unsoundness; documented soundness limitations exist |
| T02 fails with exit 2 or 3 (infrastructure) | Low | Qualification fails | Distinguishes infrastructure failure from semantic rejection; diagnostics preserved |
| `Prim.Native.Nat` not found | Low | T01/T02 fail | `native-extensions: ["nat"]` in project config; `std` mounted |
| `std.Path` (`Id`, `refl`) not found | Low | T01/T02 fail | `std` mounted at `./lib` in project config |
| Cache contamination between tests | Low | Incorrect results | Fresh `ANTT_CACHE_DIR=$(mktemp -d)` for each test |

## 3. Artifact Risks

| Risk | Probability | Impact | Mitigation |
|------|-------------|--------|------------|
| Artifact not uploaded (smoke test failure) | N/A | No artifact available | Expected behavior; diagnostics uploaded separately |
| Dynamic library mismatch on consumer system | Medium | Binary fails to run | `ldd` output recorded in manifest; consumer must match glibc or use musl build |
| Standard library symlinks broken | Low | `antt check` fails at runtime | `cp -rL` dereferences symlinks; manifest documents library requirements |
| Artifact exceeds 500 MB storage | Very Low | Upload fails | Estimated artifact ~55-100 MB, well within limit |

## 4. Operational Risks

| Risk | Probability | Impact | Mitigation |
|------|-------------|--------|------------|
| Concurrent workflow runs | Low | Resource contention | `concurrency: group: antt-build, cancel-in-progress: false` |
| Workflow triggered unintentionally | Low | Resource consumption | `workflow_dispatch` only (manual trigger) |
| No sandbox repository exists | N/A | Cannot execute | Repository creation requires owner authorization |
| No remote build attempted | N/A | No artifact produced | Next owner authorization covers one bounded remote build attempt |

## 5. Known Limitations (from AnTT upstream)

| Limitation | Relevance to Smoke Tests |
|------------|-------------------------|
| Kernel days old, 591+ known "wrong yeses" | T02 rejection provides limited confidence; not a soundness proof |
| Cache soundness issues (84 stale cache incidents) | Mitigated by fresh cache per test |
| Only x86-64 Linux extensively tested | Runner is x86-64 Ubuntu 24.04 — matches |
| No production use recommended | Smoke tests are qualification only, not production validation |

---

## 6. Qualification Dependencies

| Dependency | Status |
|------------|--------|
| Sandbox repository creation | PENDING (owner authorization required) |
| Workflow file placement in `.github/workflows/` | PENDING |
| Workflow dispatch trigger | PENDING (owner authorization required) |
| One bounded remote build attempt | PENDING (owner authorization required) |

**No installation, compilation, local execution, or remote triggering has been performed.**