# 08 - Rust Ownership, Mutability & Smart Pointers

## Overview

Decomposing large handlers to $\text{CC} \le 2$ and extracting leaf modules frequently surfaces borrow-checker errors (`E0382`, `E0597`, `E0506`, `E0596`). Fix the ownership boundary rather than scattering `.clone()` or `Arc<Mutex<T>>`.

**Core Question**: *Who owns this data, how long must it live, and is access read-only, exclusive, or shared?*

---

## Compiler Error → Design Fix Matrix

| Error | Symptom | Wrong Reflex | Root Question & Idiomatic Fix |
| :--- | :--- | :--- | :--- |
| `E0382` | Use of moved value | `.clone()` blindly | Should the helper borrow (`&T`) instead of taking ownership (`T`)? |
| `E0597` | Borrowed value does not live long enough | Slap `'static` or `Box::leak` | Return an owned value from the helper, or move binding into caller scope |
| `E0506` | Cannot assign while borrowed | Clone whole struct | End the immutable borrow scope before mutating, or split struct fields |
| `E0507` | Cannot move out of `&T` / `&mut T` | `.clone()` field out | Borrow the field (`&s.field`), use `std::mem::take` / `replace`, or consume `self` |
| `E0515` | Cannot return reference to local variable | Return `&'static` hack | Return owned `T` (`String`, `Vec<U>`, struct) instead of `&T` |
| `E0716` | Temporary value dropped while borrowed | Nested `.clone()` | Bind the temporary (`let text = ...;`) before taking slices/references |
| `E0106` | Missing lifetime specifier | Copy random `'a` everywhere | Clarify input-output tie: `fn parse<'a>(src: &'a str) -> Token<'a>` or return owned |
| `E0596` | Cannot borrow as mutable | Wrap in `RefCell` | Pass `&mut T` explicitly, or separate read phase from write phase |
| `E0499` / `E0502` | Multiple `&mut` or `&mut` + `&` overlap | Wrap struct in `Mutex` | Split disjoint fields into separate helper arguments (`(&mut self.a, &self.b)`) |

---

## Ownership & Borrowing Selection

| Pattern | Cost | When to Use |
| :--- | :--- | :--- |
| Move (`T`) | Zero | Caller transfers ownership (constructors, sinks, state transitions) |
| Shared borrow (`&T`) | Zero | Read-only inspection, validation, predicate checks (`user.is_active()`) |
| Exclusive borrow (`&mut T`) | Zero | In-place mutation by a single caller |
| `Cow<'_, T>` | Zero on borrow; alloc only on write | Function usually reads `&str`/`&[u8]` but occasionally transforms |
| `.clone()` | Alloc + copy | Value objects where an independent owned copy is genuinely required |

### Refactoring Tip: Split Borrows Across Stage Delegates
When decomposing a handler into `validate(...)` $\to$ `mutate(...)` $\to$ `format(...)`, pass `&Input` to validation, `&mut State` (or disjoint fields) to mutation, and `&Output` to formatting. Distinct borrow phases eliminate `E0502`/`E0499` naturally without runtime locks.

---

## Smart Pointers & Mutability Boundaries

| Type | Thread-Safe | Runtime Cost | Legitimate Use Case |
| :--- | :--- | :--- | :--- |
| `Box<T>` | If `T: Send/Sync` | 1 heap alloc | Recursive types, large values moved cheaply, trait objects (`Box<dyn Trait>`) |
| `Rc<T>` | No | Non-atomic refcount | Single-thread DAG/tree sharing where single ownership is impossible |
| `Arc<T>` | Yes | Atomic refcount | Read-only shared config/clients across async tasks or threads (`Arc<AppState>`) |
| `Weak<T>` | Same as `Rc`/`Arc` | Weak count check | Parent back-pointers or caches to prevent strong reference memory leaks |
| `Cell<T>` | No | Zero | Interior mutability for small `Copy` values (counters, flags) |
| `RefCell<T>` | No | Runtime borrow panic risk | Single-thread mock/test internals or localized graph mutation |
| `Mutex<T>` / `RwLock<T>` | Yes | OS/async lock contention | True cross-thread mutable state (use `RwLock` only when reads heavily dominate) |
| `Atomic*` | Yes | Lock-free CPU instr | Shared `bool`, `usize`, or sequence counters across threads |

### Guardrails
- **Prefer `Arc<T>` (immutable) over `Arc<Mutex<T>>`**: Most `AppContext` dependencies (`PgPool`, `Client`, `Config`) are already thread-safe or immutable—wrap them in `Arc<T>` directly without a `Mutex`.
- **Never hold `RefCell` borrows or `MutexGuard` across helper calls or `.await`**: Extract values into locals and drop the guard immediately.
- **Avoid `Rc` for single-owner data**: If only one struct owns a value, plain ownership + `&T` borrows are simpler, faster, and `Send`.
