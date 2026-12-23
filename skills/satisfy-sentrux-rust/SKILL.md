---
name: satisfy-sentrux-rust
description: "Use when analyzing, refactoring, or optimizing Rust codebases to satisfy Sentrux architectural quality gates while writing idiomatic, ownership-sound Rust (zero dependency cycles, CC <= 2, modular boundaries, type-driven design, safe concurrency). Keywords: sentrux, architecture score, quality signal, cyclomatic complexity, gini, modularity, acyclicity, rules.toml, dependency cycle, rust, ownership, lifetimes, typestate, concurrency, rust conventions, clippy, idiomatic rust, anti-pattern"
---

# Satisfy Sentrux (Rust Edition): Architecture & Idiomatic Quality Guide

## Overview

Sentrux evaluates codebase structural integrity through graph-theoretic static analysis, computing a compound **Quality Signal** (capped at **10,000**) as the geometric mean of 5 core metrics:

$$\text{Quality Signal} = \sqrt[5]{\text{Modularity} \times \text{Acyclicity} \times \text{Depth} \times \text{Equality} \times \text{Redundancy}}$$

Because the geometric mean multiplies all five factors, **a deficit in any single metric drags down the overall score**.

> [!CRITICAL]
> ### The Dual-Gate Mandate: Never Deceive the Metric
> **Optimizing Sentrux scores by degrading Rust code quality is strictly forbidden.**  
> Contorting code with unidiomatic hacks—such as hiding `&&` with iterator arrays, abusing branchless combinators where guard clauses are clearer, or introducing leaky `Arc<Mutex<T>>` wrappers just to silence cycle detectors—is an architectural anti-pattern.
>
> True excellence balances **high Sentrux structural scores** with **idiomatic, zero-cost, type-safe Rust**.

---

## Dual-Gate Reasoning Order (Top-Down Before Syntax Edits)

When refactoring for Sentrux or resolving compiler errors introduced by decomposition, trace top-down instead of patching symptoms with `.clone()`, `unwrap()`, or runtime locks:

1. **Domain Constraints (WHY)**: Clarify business invariants, entity vs. value object roles, lifecycle boundaries, and failure semantics.
2. **Design Choices (WHAT)**: Choose module boundaries, port traits, newtypes/typestates, and `thiserror`/`anyhow` error domains ([09-type-driven-errors](reference/09-rust-type-driven-design-and-error-handling.md)).
3. **Language Mechanics (HOW)**: Choose moves, `&T`/`&mut T`, `Cow`, or smart pointers cleanly ([08-ownership-smart-pointers](reference/08-rust-ownership-mutability-and-smart-pointers.md)).

> If fixing a borrow-checker error takes more than two mechanical workarounds, step back and redesign the ownership boundary or extract a leaf module. See [07-idiomatic-rust-and-anti-patterns.md](reference/07-idiomatic-rust-and-anti-patterns.md).

---

## Metric Deception vs. Genuine Structural Refactoring

| Target Metric | ❌ Deceptive Metric Hack (FORBIDDEN) | ✅ Idiomatic Structural Refactoring (REQUIRED) |
| :--- | :--- | :--- |
| **Complexity ($\text{CC} \le 2$)** | Hiding `&&`/`||` with `[a, b].into_iter().all(...)`. Loses short-circuiting and harms readability. | Extract cohesive predicate functions (`user.is_authorized()`), or use natural early returns. |
| **Complexity ($\text{CC} \le 2$)** | Over-complicating logic with forced branchless chains `(!cond).then_some(...).ok_or_else(...)`. | Guard clauses with early `return Err(...)` or the standard `?` operator. |
| **Acyclicity ($10,000$)** | Slapping `Arc<Mutex<T>>` or `Box<dyn Any>` everywhere to bypass borrow/cycle checks at runtime. | Leaf extraction: Move shared DTOs/types/traits to a dedicated leaf module (`types.rs` or `ports.rs`). |
| **Equality (Gini)** | Shoving nested branches into complex declarative macros just because Tree-sitter skips macro bodies. | Type-driven state machine or trait polymorphism ([09-type-driven](reference/09-rust-type-driven-design-and-error-handling.md)). |
| **Modularity ($Q$)** | Splitting modules arbitrarily into 1-line files without semantic boundaries. | Logical domain clustering: grouping related operations around entities and sub-routers. |

---

## The 5 Pillars & Targets

| Metric | Target | Normalized Derivation | Primary Idiomatic Action | Reference |
| :--- | :--- | :--- | :--- | :--- |
| **Acyclicity** | **10,000** | $10,000 \times (1 - \frac{\text{Cycle Edges}}{\text{Total Edges}})$ | Extract leaf DTOs & port traits; break circular references cleanly | [05-acyclicity](reference/05-acyclicity-and-dependency-cycles.md) |
| **Complexity Equality** | **8,500+** | $10,000 \times (1 - \text{Gini Index})$ | Decompose functions to single responsibilities ($\text{CC} \le 2$) | [02-complexity-gini](reference/02-cyclomatic-complexity-and-equality-gini.md) |
| **Redundancy** | **9,600+** | $10,000 \times (1 - \text{Duplication Ratio})$ | Deduplicate shared parsers & helpers into leaf crates/modules | [06-redundancy](reference/06-redundancy-and-code-duplication.md) |
| **Hierarchy Depth** | **8,800+** | Layer DAG depth penalty function | Maintain balanced 4–5 layer DAG (`api` $\to$ `domain` $\to$ `core`) | [04-layering-rules](reference/04-layering-boundaries-and-rules-toml.md) |
| **Modularity ($Q$)** | **7,500+** | $10,000 \times \frac{Q + 0.5}{1.5}$ | Decentralize monolithic router hubs into sub-route modules | [03-modularity-q](reference/03-modularity-q-and-community-graph.md) |

---

## Quick Reference: Idiomatic Refactoring for $\text{CC} \le 2$

Sentrux calculates function cyclomatic complexity in Rust via Tree-sitter AST nodes:
$$\text{CC} = 1 + \sum (\text{branch nodes}) + \sum (\text{logic operators})$$
Branch nodes: `if_expression`, `else_clause`, `for_expression`, `while_expression`, `loop_expression`, `match_arm`.  
Logic nodes: `binary_expression` with `&&` or `||`.

### 1. Guard Clauses & Early Returns (Eliminating `else_clause`)
- ❌ **CC = 3 (Nested)**: `if cond { return Err(...); } else { Ok(...) }`
- ✅ **CC = 2 (Idiomatic)**:
  ```rust
  if !is_valid {
      return Err(AppError::InvalidInput);
  }
  Ok(process_data())
  ```

### 2. Domain Predicates (Handling Multi-Condition Logic)
Never use iterator array hacks to hide boolean operators. Instead, encapsulate business rules into readable, testable methods or predicate functions:
- ❌ **CC = 1 (Metric Deception)**: `if [is_valid, is_admin].into_iter().all(std::convert::identity)`
- ✅ **CC = 2 (Clean & Idiomatic)**:
  ```rust
  if !user.can_access_resource(resource) {
      return Err(AppError::Unauthorized);
  }
  ```

### 3. Dispatch Tables & Typestates (Replacing Multi-Arm `match`)
- ❌ **CC = 6**: 5+ arm `match` block inside a business handler.
- ✅ **CC = 1**: Command dispatch table or typestate transitions:
  ```rust
  const HANDLERS: &[(&str, fn(&Context) -> Result<(), AppError>)] = &[
      ("start", handle_start),
      ("stop", handle_stop),
  ];
  ```

### 4. Decomposing Handlers into 3 Single-Responsibility Delegates
Split monolithic presentation/API handlers into three clean, independently testable functions ($\text{CC} \le 2$ each):
1. `validate_request_payload(req) -> Result<Validated, AppError>` ($\text{CC} \le 2$)
2. `execute_business_operation(ctx, validated) -> Result<Entity, AppError>` ($\text{CC} \le 2$)
3. `format_response_json(entity) -> Json<Response>` ($\text{CC} = 1$)

Main entry point:
```rust
pub async fn handle_request(
    State(ctx): State<AppContext>,
    Json(payload): Json<CreateRequest>,
) -> Result<Json<CreateResponse>, AppError> {
    let validated = validate_request_payload(payload)?;
    let entity = execute_business_operation(&ctx, validated).await?;
    Ok(format_response_json(entity))
}
```

---

## Complete Reference Catalog

Open only the reference files relevant to your current bottleneck or compiler error ([`reference/`](reference/)):

### Part I — Sentrux Engine & The 5 Pillars
| Ref # | Document | Scope & Triggers |
| :--- | :--- | :--- |
| **01** | [**Architecture & Scoring Engine**](reference/01-sentrux-architecture-and-scoring-engine.md) | Geometric mean formula, AST parsing pipeline, graph construction, scoring tiers. |
| **02** | [**Complexity & Equality (Gini)**](reference/02-cyclomatic-complexity-and-equality-gini.md) | Tree-sitter AST nodes, Gini math, early returns, domain predicates, stage delegates, typestate branch elimination. |
| **03** | [**Modularity ($Q$) & Community Graph**](reference/03-modularity-q-and-community-graph.md) | Newman's $Q$, hub degree penalty, sub-router delegation, domain aggregate cohesion. |
| **04** | [**Layering, Boundaries & rules.toml**](reference/04-layering-boundaries-and-rules-toml.md) | Full specification for `.sentrux/rules.toml` (`[constraints]`, `[[layers]]`, `[[boundaries]]`). |
| **05** | [**Acyclicity & Dependency Cycles**](reference/05-acyclicity-and-dependency-cycles.md) | Tarjan's SCC, leaf extraction, port traits, rejecting `Arc<Mutex<T>>` cycle-masking. |
| **06** | [**Redundancy & Code Duplication**](reference/06-redundancy-and-code-duplication.md) | Clone detection, `src/core/` utilities, `FromStr`/deserializers, DRY prudence, macro restraint. |

### Part II — Idiomatic Rust Mastery (Self-Contained)
| Ref # | Document | Scope & Triggers |
| :--- | :--- | :--- |
| **07** | [**Idiomatic Rust & Anti-Patterns**](reference/07-idiomatic-rust-and-anti-patterns.md) | Dual-Gate mandate, 3-layer reasoning, metric-deception & Rust code-smell audits, 4-question review. |
| **08** | [**Ownership, Mutability & Smart Pointers**](reference/08-rust-ownership-mutability-and-smart-pointers.md) | Fixing `E0382`, `E0597`, `E0506`, `E0507`, `E0515`, `E0716`, `E0106`, `E0596`, `E0499`, `E0502`; `&T`/`Cow`/`Box`/`Rc`/`Arc`/`Weak`/`Cell`/`RefCell`. |
| **09** | [**Type-Driven Design & Error Handling**](reference/09-rust-type-driven-design-and-error-handling.md) | Newtypes, typestates, `PhantomData`, sealed traits, DDD boundaries, `impl Trait` vs `dyn Trait` (`E0277`), `Result`/`?`, `thiserror` vs `anyhow`. |
| **10** | [**Concurrency, Lifecycle & Performance**](reference/10-rust-concurrency-lifecycle-and-performance.md) | `Send`/`Sync`, scoped locks across `.await`, CPU vs I/O, `Drop`/RAII, `OnceLock`/`LazyLock`, `with_capacity` allocation hygiene. |
| **11** | [**Coding Guidelines & Crate Hygiene**](reference/11-rust-coding-guidelines-and-crate-hygiene.md) | Naming (`no get_`, `as_`/`to_`/`into_`), modern stdlib replacements, `clippy`/`rustfmt`, `Cargo.toml` visibility (`E0425`, `E0433`, `E0603`), `unsafe` restraint. |
| **12** | [**Rust Quirks & AST Edge Cases**](reference/12-rust-quirks-and-ast-edge-cases.md) | `pub use` facade trap, macro AST parsing, `dyn Trait` boundary isolation, Rust 2021/2024 module layouts. |

### Part III — Execution, Templates & Case Studies
| Ref # | Document | Scope & Triggers |
| :--- | :--- | :--- |
| **13** | [**Sentrux CLI & MCP Cheatsheet**](reference/13-sentrux-cli-and-mcp-cheatsheet.md) | Commands (`check`, `gate`, `mcp`, `scan`), MCP tool catalog, inspecting sub-metrics & CC hotspots. |
| **14** | [**Refactoring Playbook & Workflow**](reference/14-refactoring-playbook-and-workflow.md) | 6-phase optimization workflow from baseline to 8,500+ with Dual-Gate verification. |
| **15** | [**Production rules.toml Templates**](reference/15-rules-toml-architecture-templates.md) | Drop-in templates for Clean Architecture, Web APIs (Axum/Actix), and CLIs. |
| **16** | [**Case Study: 6,500 to 8,764**](reference/16-case-study-from-6500-to-8764.md) | Empirical async Rust backend refactoring showing exact metric deltas. |
| **17** | [**CI/CD & GitHub Actions Gating**](reference/17-ci-cd-and-github-actions.md) | Automating `sentrux check` and ephemeral `sentrux gate` in CI without committing `baseline.json`. |
| **18** | [**Cross-Language Equivalency Matrix**](reference/18-cross-language-equivalency-matrix.md) | Tree-sitter AST and refactoring equivalency for TypeScript/JavaScript, Python, and Go. |

---

## Continuous Dual-Gate Verification Discipline

Before declaring any architectural refactoring complete, run the **Dual-Gate verification**:

```bash
# Gate 1: Idiomatic Rust, Correctness, and Compiler Discipline
cargo test
cargo clippy --all-targets -- -D warnings

# Gate 2: Sentrux Structural Architecture Gate
sentrux check .
```

### Self-Audit Question
> *"Did this refactoring make the code genuinely cleaner, or did it just trick the Tree-sitter node count?"*  
> If any change reduced readability, broke short-circuit semantics, or introduced unnecessary runtime wrappers, **revert it and re-architect using type-driven design ([09](reference/09-rust-type-driven-design-and-error-handling.md)) or clean ownership & leaf extraction ([08](reference/08-rust-ownership-mutability-and-smart-pointers.md))**.
