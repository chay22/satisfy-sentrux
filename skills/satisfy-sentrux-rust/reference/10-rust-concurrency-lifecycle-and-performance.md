# 10 - Rust Concurrency, Lifecycle & Performance

## Overview

Concurrent and asynchronous Rust code requires clear lock boundaries, `Send`/`Sync` discipline, and deterministic resource cleanup. Poor concurrency choices create deadlocks, `E0277` compiler errors, and bloated functions with high cyclomatic complexity.

---

## Concurrency Model Selection

| Workload | Idiomatic Choice | Avoid |
| :--- | :--- | :--- |
| **I/O-bound** (HTTP, DB queries, sockets) | `async/await` (`tokio`) | Spawning OS threads per connection |
| **CPU-bound** (hashing, compression, parsing) | `std::thread` / `rayon` / `tokio::task::spawn_blocking` | Blocking async executor worker threads |
| **Message passing / pipelines** | `mpsc` / `oneshot` / `broadcast` channels | Shared mutable `Arc<Mutex<Vec<_>>>` queues |
| **Simple counters / flags** | `AtomicBool`, `AtomicUsize` (`Ordering::Relaxed` / `Acquire`/`Release`) | Wrapping a single `bool` or `u64` in `Mutex` |
| **Read-heavy shared cache** | `RwLock` or lock-free snapshot (`ArcSwap`) | Single `Mutex` serializing all readers |

---

## Fixing `Send` / `Sync` & Async Lock Hazards (`E0277`)

1. **Never hold `std::sync::MutexGuard` or `RefCell` borrow across `.await`**:
   - A `MutexGuard` is `!Send` (or risks executor deadlock even with `tokio::sync::Mutex`).
   - Scope the lock in a short block `{ let val = state.lock()...; }` or extract a tiny helper function ($\text{CC} = 1$) before `.await`.
2. **Prevent Deadlocks via Strict Lock Ordering**:
   - Never acquire two locks simultaneously if two tasks can acquire them in opposite order. Prefer a single cohesive struct under one lock or message passing.
3. **Avoid Spurious `tokio::sync::Mutex`**:
   - For short synchronous critical sections with no `.await` inside, `std::sync::Mutex` (or `parking_lot::Mutex`) is faster and simpler—just drop the guard before awaiting.

```rust
pub async fn record_and_notify(state: &Mutex<Metrics>, client: &HttpClient, id: u64) -> Result<(), AppError> {
    let count = increment_counter(state)?;
    client.send_metric(id, count).await
}

fn increment_counter(state: &Mutex<Metrics>) -> Result<u64, AppError> {
    let mut guard = state.lock().map_err(|_| AppError::Internal("metrics lock poisoned".into()))?;
    guard.requests += 1;
    Ok(guard.requests)
}
```

---

## Resource Lifecycle & Initialization (RAII)

| Pattern | Type / Mechanism | Use Case |
| :--- | :--- | :--- |
| **Deterministic cleanup** | `Drop` trait / RAII guard struct | Closing temp files, releasing leases, rolling back uncommitted guards |
| **One-time runtime init** | `std::sync::OnceLock` | Lazy-initialized regexes, clients, or config without external crates |
| **Lazy static value** | `std::sync::LazyLock` (Rust 1.80+) | Compile-time-declared static initialized on first access |
| **Connection pooling** | `sqlx::PgPool` / `deadpool` | Pass pool by `&Pool` or cheap `.clone()` (`Arc`-backed internally) |
| **Graceful shutdown** | `CancellationToken` / `watch` channel | Signal background workers to flush and exit cleanly |

---

## Performance & Allocation Hygiene

Follow **Measure First → Optimize Hot Paths → Maintain Clean Code**:
1. **Profile before micro-optimizing**: Use `cargo bench` / `criterion` or flamegraphs (`cargo flamegraph`) rather than sacrificing clarity prematurely.
2. **Eliminate gratuitous allocations in hot paths**:
   - Pre-size known buffers with `Vec::with_capacity(n)` and `String::with_capacity(n)`.
   - Use `&str` / `&[u8]` slices instead of cloning `String` / `Vec` into helpers.
   - Use `s.bytes()` rather than `s.chars()` for ASCII checks.
   - Use `format!` or `write!` into an existing buffer instead of repeated `+` string concatenation.
   - Prefer fixed arrays `[T; N]` over `Vec` when size is statically known.
   - Use slice pattern matching (`if let [first, .., last] = items`) instead of manual index arithmetic.
