# 09 - Rust Type-Driven Design, Traits & Error Handling

## Overview

Encoding invariants in Rust's type system and error hierarchy reduces cyclomatic complexity ($\text{CC} \le 2$) naturally: once invalid states are rejected at boundaries, inner domain functions contain zero defensive branches.

---

## Type-Driven Design Patterns

| Pattern | Eliminates | Idiomatic Rust Shape |
| :--- | :--- | :--- |
| **Validated Newtype** | Repeated string/range `if` checks | `pub struct Email(String);` with `Email::parse(&str) -> Result<Self, ValidationError>` |
| **Typestate** | Runtime `status == ...` checks & invalid transitions | `struct Order<S> { id: OrderId, _state: PhantomData<S> }` (`Pending` $\to$ `Paid`) |
| **Enum State** | Boolean flag combinations (`is_paid && !is_cancelled`) | `enum PaymentState { Pending, Paid { at: std::time::SystemTime }, Failed(Reason) }` |
| **Sealed Trait** | Unintended external impls & exhaustive fallbacks | Private `mod sealed { pub trait Sealed {} }` supertrait |
| **Builder** | Constructors with 6+ `Option` args | `ConfigBuilder::new().timeout(...).build()?` |

### Example: Newtype Replacing Defensive Validation Branches
```rust
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CurrencyCode(String);

fn is_iso_alpha3(s: &str) -> bool {
    s.len() == 3 && s.bytes().all(|b| b.is_ascii_uppercase())
}

impl CurrencyCode {
    pub fn parse(raw: &str) -> Result<Self, DomainError> {
        let trimmed = raw.trim();
        if !is_iso_alpha3(trimmed) {
            return Err(DomainError::InvalidCurrency);
        }
        Ok(Self(trimmed.to_owned()))
    }
}
```
Both helpers stay at $\text{CC} = 2$, and every downstream domain function taking `&CurrencyCode` operates at $\text{CC} = 1$.

---

## Domain Modeling in Rust

| Domain Concept | Idiomatic Rust Representation | Sentrux Architectural Benefit |
| :--- | :--- | :--- |
| **Value Object** | Immutable newtype or small `#[derive(Clone, Eq, PartialEq)]` struct | Lives in leaf `types.rs`; zero cycles |
| **Entity** | Struct with typed ID (`UserId(i64)`), private fields, domain methods | Keeps invariants encapsulated; boosts Modularity $Q$ |
| **Aggregate** | Cohesive module (`src/domain/wallet/`) with narrow `pub` API | Prevents cross-module reach-ins |
| **Port / Repository** | Trait in `src/domain/ports.rs` implemented by `src/infra/` | Inverts dependencies cleanly (`infra -> domain`) |
| **Domain Event** | Exhaustive enum with typed payloads | Clear matching without stringly-typed dispatch |

---

## Static Generics vs. Dynamic Dispatch (`E0277`, `E0308`, `E0599`)

| Pattern | Dispatch | Binary Size | Runtime Cost | Sentrux & Architectural Trade-Off |
| :--- | :--- | :--- | :--- | :--- |
| `fn run<R: Repo>(r: &R)` | Static | Monomorphized | Zero (inlinable) | Best for hot paths and small internal traits; caller only imports trait module |
| `fn run(r: &impl Repo)` | Static | Monomorphized | Zero | Clean parameter syntax; return `impl Trait` hides concrete type |
| `fn run(r: &dyn Repo)` | Dynamic | Minimal | vtable call | Best for heterogeneous collections or plugin-like DI containers |
| `Arc<dyn Repo>` | Dynamic | Minimal | Arc + vtable | Standard Axum/Actix state injection; cleanly decouples `api` from `infra` |

- **Fixing `E0277` (trait bound not satisfied)**: Verify the trait is in scope (`use ...`), check `Send + Sync` bounds on async traits, or implement the missing standard trait (`From`, `Display`, `Debug`).
- **Avoid `Box<dyn Any>`**: If downcasting seems necessary, replace with an enum or typed trait method.

---

## Error Handling & Resilience Boundaries

| Construct | When to Use | Rule |
| :--- | :--- | :--- |
| `Result<T, E>` + `?` | Any recoverable failure (I/O, parsing, validation, DB, network) | Never `.unwrap()` in production paths |
| `Option<T>` | Absence is normal (cache miss, optional config field) | Convert to `Result` at domain boundary via `.ok_or(DomainError::NotFound)?` |
| `expect("invariant")` | Truly impossible states proven by construction | Must explain *why* invariant holds; never use on external input |
| `thiserror` | Libraries and domain/core layers | Typed error enums with `#[from]` conversions; callers can match variants |
| `anyhow` | Binaries, CLI entrypoints, top-level workers | Rich `.context("...")` chains without exposing internal library types |

### Transient vs. Permanent Errors & Resilience
Separate retryable infrastructure faults from permanent domain rejections at the `infra/` boundary:
- **Permanent** (`InvalidInput`, `Unauthorized`, `NotFound`): Fail fast, return `4xx`, never retry.
- **Transient** (`Timeout`, `RateLimited`, `ConnectionReset`): Wrap external calls in `tokio::time::timeout`, bounded exponential backoff retries, or circuit breakers in `infra/`—keeping retry loops isolated from `domain/` logic.
