# Satisfy Sentrux Skills

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

**Satisfy Sentrux skills guide AI coding agents to systematically satisfy Sentrux architectural quality gates, eliminate dependency cycles, reduce cyclomatic complexity, and achieve 8,500+ to 9,000+ quality scores—without sacrificing idiomatic code quality.**

---

## ⚠️ Important: Pick Only ONE Skill

This repository provides **two distinct skills**. They share the same core architectural goal, but are customized for different environments:

| Skill | Focus | Best For |
| :--- | :--- | :--- |
| **`satisfy-sentrux`** | **Language-Agnostic** | Projects written in TypeScript, Python, Go, Java, C#, or mixed polyglot repositories. |
| **`satisfy-sentrux-rust`** | **Rust-Specialized** | Pure Rust codebases requiring Rust-specific AST rules, borrow checker navigation, and Cargo workspace layouts. |

> [!WARNING]
> **Do NOT install or enable both skills at the same time.**  
> They are mutually exclusive alternatives designed for the same architectural gate. Install **only one skill** that matches your project stack.

---

## Installation

Install directly from GitHub using [`install.sh`](install.sh) (requires only `curl` and `tar`, with zero external package managers or third-party registries).

### Option A: Interactive Installer (`curl`)
Run the installer without flags to interactively choose your skill, agent harness(es), and project vs. global scope:

```bash
curl -fsSL https://raw.githubusercontent.com/chay22/satisfy-sentrux/main/install.sh | bash
```

### Option B: Direct One-Line Install

By default, one-line installs target `.agents/skills` (Antigravity & universal `.agents` standard) in the current project directory:

**For language-agnostic / general projects:**
```bash
curl -fsSL https://raw.githubusercontent.com/chay22/satisfy-sentrux/main/install.sh | bash -s -- --skill satisfy-sentrux
```

**For Rust-focused projects:**
```bash
curl -fsSL https://raw.githubusercontent.com/chay22/satisfy-sentrux/main/install.sh | bash -s -- --skill satisfy-sentrux-rust
```

**Install for Claude Code (or multiple harnesses at once):**
```bash
# Claude Code only (project-local .claude/skills)
curl -fsSL https://raw.githubusercontent.com/chay22/satisfy-sentrux/main/install.sh | bash -s -- --skill satisfy-sentrux --agent claude

# Both Antigravity (.agents/skills) and Claude Code (.claude/skills)
curl -fsSL https://raw.githubusercontent.com/chay22/satisfy-sentrux/main/install.sh | bash -s -- --skill satisfy-sentrux --agent agents,claude
```

> [!TIP]
> To install globally in your home directory, append `-g` (or `--global`). To pin a specific tag or commit SHA, pass `--ref <ref>`:
> ```bash
> curl -fsSL https://raw.githubusercontent.com/chay22/satisfy-sentrux/main/install.sh | bash -s -- --skill satisfy-sentrux --agent agents,claude -g
> ```

### Supported Agent Harnesses

Pass any of the following via `--agent <name>` (comma-separated or repeated):

| Harness Flag | Aliases | Project Path (default) | Global Path (`-g`) |
| :--- | :--- | :--- | :--- |
| `agents` *(default)* | `antigravity`, `universal` | `.agents/skills` | `~/.agents/skills` |
| `claude` | `claude-code` | `.claude/skills` | `~/.claude/skills` |
| `cursor` | — | `.cursor/skills` | `~/.cursor/skills` |
| `codex` | — | `.codex/skills` | `~/.codex/skills` |
| `opencode` | — | `.opencode/skills` | `~/.config/opencode/skills` |
| `windsurf` | — | `.windsurf/skills` | `~/.codeium/windsurf/skills` |
| `copilot` | `github` | `.github/skills` | `~/.copilot/skills` |
| `gemini` | — | `.gemini/skills` | `~/.gemini/skills` |
| `detected` | — | Existing harness directories in workspace (falls back to `agents`) | Existing harness directories in `$HOME` |
| `all` | — | All supported harness directories above | All supported global directories above |

For any other harness or custom directory, pass `--dir <path>`. You can also pass `--replace` to automatically remove the mutually exclusive sibling skill if it is already installed in the target directory, or `--dry-run` to preview the installation paths.

### Option C: Manual / Local Clone Install

If you prefer inspecting files locally before installing:

```bash
git clone --depth 1 https://github.com/chay22/satisfy-sentrux.git /tmp/satisfy-sentrux
/tmp/satisfy-sentrux/install.sh --skill satisfy-sentrux --agent agents
rm -rf /tmp/satisfy-sentrux
```

---

## 🦀 Self-Contained Idiomatic Rust Quality (`satisfy-sentrux-rust`)

> [!IMPORTANT]
> **Never sacrifice idiomatic Rust for metric gaming.**  
> Hiding `&&` with iterator arrays, abusing branchless combinators, or slapping `Arc<Mutex<T>>` everywhere to deceive Sentrux score metrics is an anti-pattern. Real structural excellence requires balancing high Sentrux scores with idiomatic Rust code.

`satisfy-sentrux-rust` is **100% self-contained** with no external skill downloads required. It combines Sentrux architectural rules with built-in Rust mastery references covering:
- **Dual-Gate Reasoning & Anti-Patterns**: 3-layer top-down reasoning (Domain → Design → Mechanics) and metric-deception audits
- **Ownership, Mutability & Smart Pointers**: Resolving `E0382`/`E0597`/`E0596` cleanly during function and module decomposition without `.clone()` abuse
- **Type-Driven Design & Error Handling**: Newtypes, typestates, `impl Trait` vs `dyn Trait`, `Result`/`?`, `thiserror` vs `anyhow`
- **Concurrency, Lifecycle & Coding Guidelines**: `Send`/`Sync`, lock scoping across `.await`, RAII/`Drop`, `OnceLock`/`LazyLock`, naming, and crate hygiene

---

## What These Skills Do

[Sentrux](https://github.com/chay22/satisfy-sentrux) uses structural static analysis to evaluate codebase health, calculating an overall **Quality Signal** (up to 10,000) using the geometric mean of 5 pillars:

$$\text{Quality Signal} = \sqrt[5]{\text{Modularity} \times \text{Acyclicity} \times \text{Depth} \times \text{Equality} \times \text{Redundancy}}$$

These skills teach coding agents how to:
1. **Eliminate Dependency Cycles (Acyclicity $\to$ 10,000):** Extract leaf types and break circular dependencies via Tarjan's SCC analysis.
2. **Flatten Cyclomatic Complexity (Equality Gini $\to$ 8,500+):** Refactor functions to maintain $\text{CC} \le 2$ using early returns, lookup tables, and single-responsibility handlers without cheating AST counts.
3. **Decentralize Hubs (Modularity $Q \to$ 7,500+):** Remove monolithic barrel files and central routers that trigger Newman's modularity penalties.
4. **Enforce Clean Boundaries (Hierarchy Depth $\to$ 8,800+):** Organize code into balanced 4–5 layer DAGs and configure `.sentrux/rules.toml`.
5. **Deduplicate Logic (Redundancy $\to$ 9,600+):** Consolidate shared utilities into zero-dependency leaf modules.

---

## References

Each skill contains a complete `SKILL.md` instruction file along with deep-dive architectural documentation in its `reference/` directory:

- [**satisfy-sentrux/SKILL.md**](https://github.com/chay22/satisfy-sentrux/blob/main/skills/satisfy-sentrux/SKILL.md)  
  *Language-Agnostic Edition.* Universal architectural guidelines and AST refactoring rules for TypeScript, Python, Go, Java, C#, and polyglot stacks to pass `sentrux check` quality gates.

- [**satisfy-sentrux-rust/SKILL.md**](https://github.com/chay22/satisfy-sentrux/blob/main/skills/satisfy-sentrux-rust/SKILL.md)  
  *Rust Edition.* Self-contained Rust optimization guide tailored for Rust Tree-sitter AST nodes (`match_arm`, `if_expression`), ownership/borrow-checker safety, type-driven design, concurrency, and Cargo workspaces—rejecting metric-deception hacks.

---

## License & Acknowledgments

This project is licensed under the [MIT License](LICENSE).

Portions of the Rust architectural reasoning, coding conventions, and anti-pattern guidance bundled in `satisfy-sentrux-rust` were adapted and rewritten from [actionbook/rust-skills](https://github.com/actionbook/rust-skills) (MIT License, ZhangHanDong).
