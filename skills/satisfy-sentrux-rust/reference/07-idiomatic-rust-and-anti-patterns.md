# 07 - Idiomatic Rust & Anti-Pattern Audit

## Overview: The Dual-Gate Mandate

High Sentrux scores achieved by degrading Rust readability or bypassing compiler guarantees fail the **Dual-Gate Mandate**:
1. **Idiomatic Rust Gate**: Sound ownership, zero-cost abstractions, explicit error propagation, and zero Clippy warnings (`cargo clippy --all-targets -- -D warnings`).
2. **Sentrux Structural Gate**: Balanced 4–5 layer DAG, zero dependency cycles, low Gini complexity ($\text{CC} \le 2$), and high modularity ($Q \ge 7,500$).

Never game Tree-sitter AST metrics at the expense of runtime semantics or maintainability.

---

## Three-Layer Reasoning Order

Before editing code to resolve a Sentrux violation or compiler error, reason top-down—never jump straight to `.clone()`, `Arc<Mutex<T>>`, or syntax contortions:

1. **Domain Constraints (WHY)**: Clarify business invariants, entity vs. value object roles, lifecycle boundaries, and failure semantics.
2. **Design Choices (WHAT)**: Choose module boundaries, trait contracts, typestates, or error domains that enforce those invariants statically.
3. **Language Mechanics (HOW)**: Select moves, borrows (`&T`/`&mut T`), lifetimes, or smart pointers (`Cow`, `Box`, `Arc`) to express the design cleanly.

> **Escalation Rule**: If fixing a borrow-checker or lifetime error takes more than two mechanical workarounds, step back and redesign the ownership boundary or extract a leaf module.

**Example (fixing `E0382` after splitting a handler into stage delegates):**
- ❌ **Symptom patch**: `validate_order(order.clone())?; persist_order(order).await`
- ✅ **Boundary fix**: Borrow read-only validation (`validate_order(&order)?;`), then transfer ownership into persistence (`persist_order(order).await`). Zero extra allocations and zero ownership friction.

---

## Anti-Pattern Audit Matrix

### Sentrux Metric-Deception Anti-Patterns (Strictly Forbidden)

| Anti-Pattern | Why It Fails | Idiomatic Replacement |
| :--- | :--- | :--- |
| `[a, b].into_iter().all(...)` to hide `&&` | Breaks short-circuiting, evaluates eagerly, hurts readability | Extract a cohesive domain predicate (`user.can_access()`) |
| Forced `(!cond).then_some(...).ok_or_else(...)` chains | Obscures simple control flow with closure gymnastics | Guard clauses with early `return Err(...)` and `?` |
| Hiding branches inside `macro_rules!` | Tree-sitter skips macro body, but obscures logic & diagnostics | Decompose into small generic functions or trait methods |
| `Arc<Mutex<T>>` / `Box<dyn Any>` for mutual refs | Masks cycles at runtime; Sentrux still sees import/call cycles | Extract shared DTOs/traits downward to a leaf module |
| Splitting 1-line files arbitrarily | Destroys cohesion without real architectural boundaries | Cluster operations around domain aggregates |
| Merging distinct domain structs for DRY | Couples unrelated business models to reduce line count | Deduplicate only shared infra/utilities in `src/core/` |

### General Rust Code Smells

| Code Smell | Root Design Issue | Idiomatic Fix |
| :--- | :--- | :--- |
| `.clone()` everywhere | Unclear ownership or missing borrows in signatures | Accept `&T` / `&str` / slices; return owned data from constructors |
| `.unwrap()` / `.expect()` in request paths | Missing recoverable error modeling | Return `Result<T, E>` and propagate with `?` |
| `String` parameters where read-only | Unnecessary heap allocation at call sites | Accept `&str`, or `Cow<'_, str>` when mutation is conditional |
| Index loops (`for i in 0..vec.len()`) | Imperative indexing risks bounds panics and raises CC | Use iterators (`.iter().map(...)`), slices, or `windows()` |
| Many `pub` struct fields | Broken encapsulation causes cross-layer coupling | Keep fields private; expose validated constructors & methods |
| Giant enums / match blocks | Missing polymorphism or state separation | Extract trait implementations, dispatch tables, or typestates |
| OOP inheritance via `Deref` | Misleading implicit coercion and surprise method resolution | Use explicit composition or trait bounds |
| Ignoring `#[must_use]` results | Silently dropped errors or futures | Handle `Result`, `.await` futures, or explicitly document `let _ =` |

---

## Pre-Commit 4-Question Self-Audit

Before accepting any refactoring pass:
1. *Did any edit hide `&&`/`||` or branching behind iterators or macros purely to lower AST counts?*
2. *Did I introduce `.clone()`, `Arc<Mutex<T>>`, or `RefCell` to avoid fixing an ownership or module boundary?*
3. *Would an experienced Rust engineer find every function clearer and safer than before?*
4. *Do `cargo test`, `cargo clippy --all-targets -- -D warnings`, and `sentrux check .` all pass cleanly?*

If Question 1 or 2 is "Yes", **revert and re-architect**.
