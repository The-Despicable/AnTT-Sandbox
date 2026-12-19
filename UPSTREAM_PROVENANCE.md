# Upstream Provenance

This document records the provenance of all upstream dependencies used by the
AnTT-Sandbox workflow.

## Primary Source

| Field | Value |
|-------|-------|
| Repository | https://github.com/anthropics/rattle |
| Branch | main |
| Commit SHA | 3237c1496bb7566637d2bacf51c67d8c984d4e56 |
| Commit message | "Initial release" |
| Tag | None (single commit) |
| Release | None (no prebuilt binaries) |

## Rust Toolchain

| Field | Value |
|-------|-------|
| Channel | nightly-2026-08-15 |
| Profile | minimal |
| Components | clippy, rustfmt |
| Source file | `antt/rust-toolchain.toml` (pinned in upstream) |

## Cargo Lockfile

| Field | Value |
|-------|-------|
| File | `antt/Cargo.lock` |
| Format version | 4 |
| SHA-256 | c8c347f6a3fadb2ff47ae90d5407c86db8d345a13157a2f02df9d7765ea49447 |
| Lines | 414 |

## Cargo Packages and Binaries

| Package | Path | Produces Binary | Binary Name |
|---------|------|-----------------|-------------|
| `antt` | `antt/crates/antt/` | Yes (`src/main.rs`) | `antt` |
| `antt-core` | `antt/crates/antt-core/` | Yes (`src/main.rs`) | `antt-core` |
| `antt-cli` | `antt/crates/antt-cli/` | No (library only) | N/A |

Note: `antt-cli` is a library dependency of the `antt` package; it does not
produce a standalone binary. The `antt` binary is produced by the `antt`
package, which depends on `antt-cli`.

## Third-Party GitHub Actions

All third-party actions are pinned to immutable commit hashes:

| Action | Commit Hash | Version | Purpose |
|--------|-------------|---------|---------|
| `actions/checkout` | 11bd71901bbe5b1630ceea73d27597364c9afc83 | v4.2.2 | Checkout upstream source |
| `actions/upload-artifact` | 45455846e1d7a5e131a9ce3b9571e0e7e437b02f | v4.4.3 | Upload build artifact |

The Rust toolchain is installed directly via the runner's existing `rustup`
rather than a third-party toolchain action.

## Workflow Inputs

The workflow uses fixed, pinned values (no configurable inputs):
- Commit SHA: 3237c1496bb7566637d2bacf51c67d8c984d4e56
- Toolchain: nightly-2026-08-15
- Job timeout: 120 minutes

## Verification

All identifiers are verified against the upstream repository at the pinned
commit. No substitution of upstream version is permitted.