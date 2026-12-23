# 11 - Rust Coding Guidelines & Crate Hygiene

## Overview

Consistent Rust conventions keep functions readable, Clippy-clean, and free of outdated crate boilerplate—ensuring that refactoring for Sentrux produces idiomatic production Rust.

---

## Idiomatic Rust Naming & Style

| Convention | Rule | Example |
| :--- | :--- | :--- |
| **No `get_` prefix on getters** | Name getters after the field | `fn name(&self) -> &str` (not `get_name`) |
| **Borrow-cheap vs. expensive conversions** | `as_` (cheap borrow), `to_` (alloc/copy), `into_` (consumes `self`) | `as_bytes()`, `to_string()`, `into_inner()` |
| **Iterator methods** | `iter()` (`&T`), `iter_mut()` (`&mut T`), `into_iter()` (`T`) | `collection.iter()` |
| **Case conventions** | `snake_case` (fn/var/mod), `PascalCase` (types/traits), `SCREAMING_SNAKE_CASE` (const/static) | `const MAX_RETRIES: usize = 3;` |
| **Meaningful lifetimes** | Name non-trivial lifetimes semantically | `<'src, 'ctx>` instead of `<'a, 'b>` everywhere |
| **Variable shadowing** | Shadow when transforming parsed/validated values | `let port: u16 = raw_port.parse()?;` |
| **Documentation** | `///` on public items, `//!` at module top | Document invariants, panics, and errors |

---

## Modern Stdlib vs. Legacy Crates & Patterns

| Legacy / Deprecated | Modern Idiomatic Replacement | Notes |
| :--- | :--- | :--- |
| `lazy_static!` | `std::sync::LazyLock` (Rust 1.80+) / `OnceLock` (1.70+) | Zero extra dependency |
| `once_cell::sync::{OnceCell, Lazy}` | `std::sync::{OnceLock, LazyLock}` | Built into `std` |
| `try!()` macro | `?` operator | Standard since Rust 2018 |
| `failure` / `error-chain` | `thiserror` (libs) / `anyhow` (apps) | Minimal, zero-magic |
| Manual `TryFrom` / `FromStr` helpers | Standard `impl FromStr` / `impl TryFrom` | Plays cleanly with `?` and Sentrux deduplication |
| `std::sync::mpsc` (high contention) | `tokio::sync::mpsc` (async) or `crossbeam::channel` (sync multi-producer/consumer) | Match runtime model |

---

## `Cargo.toml`, Visibility & Crate Hygiene (`E0425`, `E0433`, `E0603`)

1. **Minimize dependency bloat**: Audit `Cargo.toml` before adding crates; prefer `std` (`OnceLock`, `LazyLock`, `std::io`) when sufficient.
2. **Tighten module visibility**:
   - Default to private; use `pub(crate)` for internal cross-module sharing and `pub` only for true crate APIs.
   - Fixing `E0603` (private item): check whether the caller *should* access that item at all before blindly making it `pub`—often a boundary violation (`domain` reaching into `infra`) is the real bug.
3. **Feature flags & workspace layout**:
   - Keep `default` features minimal in library crates.
   - In multi-crate Cargo workspaces, lift shared domain models/errors into a leaf workspace crate (`crates/core` or `crates/domain`) so workspace dependencies form a strict DAG.
4. **Lint discipline**:
   - Enforce `cargo clippy --all-targets -- -D warnings` and `cargo fmt --check` on every change.
   - Avoid `unsafe` for convenience; if `unsafe` is strictly required (e.g., FFI), isolate it inside a small safe wrapper module with a `// SAFETY:` invariant proof.
