# Upstream Provenance

All values below were read from the pinned upstream checkout at commit
`3237c1496bb7566637d2bacf51c67d8c984d4e56` and from the GitHub API for action tags.

## Primary source

| Field | Value |
|-------|-------|
| Repository | https://github.com/anthropics/rattle |
| Branch | main |
| Commit SHA | `3237c1496bb7566637d2bacf51c67d8c984d4e56` |
| Commit message | "Initial release" |
| Tag / release | None / none |

## Rust toolchain

| Field | Value |
|-------|-------|
| Channel | `nightly-2026-08-15` |
| Profile | minimal (no extra components) |
| Source file | `antt/rust-toolchain.toml` |

The workflow asserts that `rustup show active-toolchain` names this exact toolchain from
`rattle-upstream/antt` before building.

## Cargo lockfile

| Field | Value |
|-------|-------|
| File | `antt/Cargo.lock` |
| Format version | 4 |
| SHA-256 | `c8c347f6a3fadb2ff47ae90d5407c86db8d345a13157a2f02df9d7765ea49447` |

The build uses `--locked`.

## Cargo packages and binaries

| Package | Path | Binary |
|---------|------|--------|
| `antt` | `antt/crates/antt/` (`src/main.rs`) | `antt` |
| `antt-core` | `antt/crates/antt-core/` (`src/main.rs`) | `antt-core` |
| `antt-cli` | `antt/crates/antt-cli/` | library only, no binary |

Only `antt` and `antt-core` are built. The full Rattle compiler is never built.

## Pinned GitHub Actions

| Action | Commit SHA | Upstream tag | Purpose |
|--------|-----------|--------------|---------|
| `actions/checkout` | `11bd71901bbe5b1630ceea73d27597364c9af683` | v4.2.2 | checkout (sandbox and upstream) |
| `actions/upload-artifact` | `b4b15b8c7c6ac21ea08fcf65892d2ee8f75cf882` | v4.4.3 | artifact upload |
| `actions/download-artifact` | `d3f86a106a0bac45b974a628896c90dbdf5c8093` | v4.3.0 | artifact download in verification job |

Tag-to-SHA mapping was verified with the GitHub API. Newer upstream releases exist
(`actions/checkout` v7.0.1 `3d3c42e5aac5ba805825da76410c181273ba90b1`,
`actions/upload-artifact` v7.0.2 `cf430e030ddbb5b0abf93d22962f4752f3646cd9`). They were
**not** adopted: any bump requires owner instruction.

The Rust toolchain is installed directly with the runner's `rustup`; no third-party toolchain
action is used.

## musl target

Upstream's `rattle/bootstrap/steps.sh` builds `antt` with
`--target x86_64-unknown-linux-musl`, so the target is supported upstream. Upstream also uses a
patched mimalloc path (`rattle/bootstrap/image/for-antt`) and `rust-lld` for a fully static
image; this harness does not replicate that setup. The `musl` input is therefore experimental
and off by default.

## Verification rule

This repository qualifies a build. It does not establish AnTT kernel soundness; see
`SECURITY_NOTES.md` and upstream's trusted-base documentation.
