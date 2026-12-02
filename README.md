<!--
SPDX-FileCopyrightText: 2026 Copyright (c) Contributors to the Eclipse Foundation

See the NOTICE file(s) distributed with this work for additional
information regarding copyright ownership.

This program and the accompanying materials are made available under the
terms of the Apache License Version 2.0 which is available at
https://www.apache.org/licenses/LICENSE-2.0

SPDX-License-Identifier: Apache-2.0
-->

# mbedtls-rs

Rust FFI bindings and safe wrapper for [Mbed-TLS 4.0.0](https://github.com/Mbed-TLS/mbedtls),
with async (Tokio) TLS stream support.

Mbed-TLS patched to support RFC 8449 on TLS 1.2 and Ed25519 crypto as required by CDA.

## Crates

| Crate | Description |
|---|---|
| `mbedtls-sys` | Raw FFI bindings (pre-generated, no clang required for builds) |
| `mbedtls-rs` | Safe Rust wrapper with async `tokio::io` TLS stream support |

## Workspace layout

```
mbedtls-rs/
|-- Cargo.toml                 workspace root
|-- mbedtls-sys/
|   |-- Cargo.toml
|   |-- build.rs               cmake build + optional bindgen regen
|   |-- wrapper.h              bindgen input header
|   |-- src/
|   |   |-- lib.rs
|   |   `-- bindings.rs        pre-generated, committed
|   |-- csrc/                  ed25519 PSA driver shim (C)
|   |-- patches/               unified diffs applied to vendor source
|   `-- vendor/
|       `-- mbedtls-4.0.0/     pre-patched mbedtls source (committed)
|-- mbedtls-rs/
|   |-- Cargo.toml
|   `-- src/                   safe wrapper + async TLS stream
`-- scripts/
    |-- refresh-vendor.sh      upgrade vendor source + re-apply patches
    `-- regenerate-bindings.sh regenerate src/bindings.rs (requires clang)
```

## Patches

Two patches live in `mbedtls-sys/patches/` and are applied to the vendored source:

| Patch | Description |
|---|---|
| `record-size-limit-tls12.patch` | Extends RFC 8449 `record_size_limit` to TLS 1.2 |
| `ed25519-psa-driver.patch` | Adds Ed25519 / PureEdDSA support via PSA accelerator |

The Ed25519 math is implemented in Rust (`ed25519-dalek`) and bridged into the PSA
driver layer via the `rust_ed25519_verify` FFI call.

## Vendored source

The vendored tree contains only inputs needed by the static library build.
Upstream tests, programs, documentation, CI metadata, development scripts, and
unused configuration profiles are removed by `scripts/refresh-vendor.sh`.
Upstream license files and required CMake metadata remain in the tree.

## Building

Normal build:

```sh
cargo build
```

Bindings are pre-generated in `mbedtls-sys/src/bindings.rs` and compiled directly.

## Upgrading mbedtls

```sh
# 1. Edit MBEDTLS_VERSION + TARBALL_SHA in scripts/refresh-vendor.sh
# 2. Run the refresh script
scripts/refresh-vendor.sh

# 3. If patches no longer apply cleanly the script will fail.
#    Update the patches manually, then re-run.

# 4. Regenerate bindings (requires clang)
scripts/regenerate-bindings.sh

# 5. Build and test
cargo build
cargo test
```

## Regenerating bindings

After updating vendor source or patches:

```sh
scripts/regenerate-bindings.sh
```

⚠️ Requires clang! The script runs `cargo build --features generate-bindings` for
`mbedtls-sys`, which writes the updated `src/bindings.rs` in-place.

## Using in downstream workspaces

### Bazel

Fetch mbedtls-rs as a source archive and declare its crate universe in the
consuming module. A `bazel_dep` does not work: rules_rust 0.71.1 and later
reject a crate universe without `lockfile` in a non-root module, and this
repository ships none. The BUILD files here load `@rules_cc` and `@rules_rust`
and expect the crate hub to be named `mbedtls_crates`:

```starlark
bazel_dep(name = "rules_cc", version = "0.2.18")
bazel_dep(name = "rules_rust", version = "0.71.3")

http_archive = use_repo_rule("@bazel_tools//tools/build_defs/repo:http.bzl", "http_archive")

http_archive(
    name = "mbedtls-rs",
    integrity = "sha256-...",
    strip_prefix = "mbedtls-rs-GIT_REV",
    urls = ["https://github.com/eclipse-opensovd/mbedtls-rs/archive/GIT_REV.tar.gz"],
)

# A wrapper .bzl that re-exports the rules_rust crate extension
# (`crate = _crate`) gives this hub its own extension identity.
mbedtls_crates = use_extension("//bazel/crates:mbedtls_extension.bzl", "crate")
mbedtls_crates.from_cargo(
    name = "mbedtls_crates",
    cargo_lockfile = "@mbedtls-rs//:Cargo.lock",
    manifests = ["@mbedtls-rs//:Cargo.toml"],
    skip_cargo_lockfile_overwrite = True,
)
use_repo(mbedtls_crates, "mbedtls_crates")
```

Then depend on `@mbedtls-rs//:mbedtls_rs`. The consuming module may add its
own `lockfile = ...` to pin the resolved crates. For a working example see
[eclipse-score/diagnostics](https://github.com/eclipse-score/diagnostics):
[`MODULE.bazel`](https://github.com/eclipse-score/diagnostics/blob/main/MODULE.bazel)
and
[`bazel/crates/mbedtls_extension.bzl`](https://github.com/eclipse-score/diagnostics/blob/main/bazel/crates/mbedtls_extension.bzl).

Within this repository the crate universe is generated from `Cargo.toml`
and `Cargo.lock`; no crate-universe lockfile is committed. After changing
Cargo dependencies, update `Cargo.lock` with Cargo and rebuild:

```sh
cargo update -p <crate>
bazel build //:mbedtls_rs
```

The Bazel module lockfile is disabled (`--lockfile_mode=off` in
`.bazelrc`), so `MODULE.bazel.lock` is never written.

### Cargo

Add as a git dependency:

```toml
[dependencies]
mbedtls-rs = { git = "https://github.com/eclipse-opensovd/mbedtls-rs", rev = "GIT_REV" }
```

For local development, add a `[patch]` override in the downstream workspace's
root `Cargo.toml`:

```toml
[patch."https://github.com/eclipse-opensovd/mbedtls-rs"]
mbedtls-sys = { path = "../mbedtls-rs/mbedtls-sys" }
mbedtls-rs  = { path = "../mbedtls-rs/mbedtls-rs" }
```

Cargo reads `[patch]` sections from manifests. The patch replaces crates
resolved from the matching git source while preserving the git dependency in
the downstream package manifest.

License: Apache-2.0
