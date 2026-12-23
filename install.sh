#!/usr/bin/env bash
set -euo pipefail

REPO_OWNER="chay22"
REPO_NAME="satisfy-sentrux"
DEFAULT_REF="main"
REF="${SATISFY_SENTRUX_REF:-$DEFAULT_REF}"

SKILL=""
AGENTS_RAW=""
SCOPE=""
CUSTOM_DIR=""
REPLACE_CONFLICT=0
FORCE_REMOTE=0
DRY_RUN=0
TMP_DIR=""

cleanup() {
  if [ -n "${TMP_DIR:-}" ] && [ -d "$TMP_DIR" ]; then
    rm -rf "$TMP_DIR"
  fi
}
trap cleanup EXIT

print_usage() {
  cat <<'EOF'
Satisfy Sentrux Direct Installer

Usage:
  install.sh [OPTIONS]

Options:
  -s, --skill <name>     Skill to install: satisfy-sentrux | satisfy-sentrux-rust
  -a, --agent <list>     Target harness(es), comma-separated or repeated:
                           agents (default, Antigravity / universal .agents/skills)
                           antigravity, claude, cursor, codex, opencode,
                           windsurf, copilot, gemini, detected, all
  -g, --global           Install to user home directory instead of current project
  -l, --local            Install to current project directory (default)
  -d, --dir <path>       Install into a custom skills parent directory
      --ref <ref>        Git branch, tag, or commit SHA (default: main)
      --replace          Remove the mutually-exclusive sibling skill if present
      --remote           Force download from GitHub even inside a local clone
      --dry-run          Print planned operations without writing files
  -h, --help             Show this help message

Examples:
  curl -fsSL https://raw.githubusercontent.com/chay22/satisfy-sentrux/main/install.sh | bash
  curl -fsSL https://raw.githubusercontent.com/chay22/satisfy-sentrux/main/install.sh | bash -s -- --skill satisfy-sentrux
  curl -fsSL https://raw.githubusercontent.com/chay22/satisfy-sentrux/main/install.sh | bash -s -- --skill satisfy-sentrux-rust --agent agents,claude -g
EOF
}

is_interactive() {
  [ -r /dev/tty ] && [ -t 1 ]
}

prompt_tty() {
  local prompt_text="$1"
  local reply=""
  printf '%s' "$prompt_text" >/dev/tty
  IFS= read -r reply </dev/tty || true
  printf '%s' "$reply"
}

validate_skill() {
  case "$1" in
    satisfy-sentrux|satisfy-sentrux-rust)
      return 0
      ;;
    *)
      printf 'Error: unsupported skill "%s". Choose "satisfy-sentrux" or "satisfy-sentrux-rust".\n' "$1" >&2
      return 1
      ;;
  esac
}

sibling_skill() {
  if [ "$1" = "satisfy-sentrux" ]; then
    printf 'satisfy-sentrux-rust'
  else
    printf 'satisfy-sentrux'
  fi
}

normalize_agent() {
  case "$1" in
    agents|antigravity|universal)
      printf 'agents'
      ;;
    claude|claude-code)
      printf 'claude'
      ;;
    cursor)
      printf 'cursor'
      ;;
    codex)
      printf 'codex'
      ;;
    opencode)
      printf 'opencode'
      ;;
    windsurf)
      printf 'windsurf'
      ;;
    copilot|github)
      printf 'copilot'
      ;;
    gemini)
      printf 'gemini'
      ;;
    detected|all)
      printf '%s' "$1"
      ;;
    *)
      printf 'Error: unsupported agent harness "%s".\n' "$1" >&2
      return 1
      ;;
  esac
}

resolve_agent_dir() {
  local agent="$1"
  local scope="$2"

  if [ "$scope" = "global" ]; then
    case "$agent" in
      agents)   printf '%s/.agents/skills' "$HOME" ;;
      claude)   printf '%s/.claude/skills' "$HOME" ;;
      cursor)   printf '%s/.cursor/skills' "$HOME" ;;
      codex)    printf '%s/.codex/skills' "$HOME" ;;
      opencode) printf '%s/.config/opencode/skills' "$HOME" ;;
      windsurf) printf '%s/.codeium/windsurf/skills' "$HOME" ;;
      copilot)  printf '%s/.copilot/skills' "$HOME" ;;
      gemini)   printf '%s/.gemini/skills' "$HOME" ;;
    esac
  else
    case "$agent" in
      agents)   printf '%s/.agents/skills' "$PWD" ;;
      claude)   printf '%s/.claude/skills' "$PWD" ;;
      cursor)   printf '%s/.cursor/skills' "$PWD" ;;
      codex)    printf '%s/.codex/skills' "$PWD" ;;
      opencode) printf '%s/.opencode/skills' "$PWD" ;;
      windsurf) printf '%s/.windsurf/skills' "$PWD" ;;
      copilot)  printf '%s/.github/skills' "$PWD" ;;
      gemini)   printf '%s/.gemini/skills' "$PWD" ;;
    esac
  fi
}

detect_agents() {
  local scope="$1"
  local found=""

  if [ "$scope" = "global" ]; then
    [ -d "$HOME/.agents" ] && found="${found} agents"
    [ -d "$HOME/.claude" ] && found="${found} claude"
    [ -d "$HOME/.cursor" ] && found="${found} cursor"
    [ -d "$HOME/.codex" ] && found="${found} codex"
    [ -d "$HOME/.config/opencode" ] && found="${found} opencode"
    [ -d "$HOME/.codeium/windsurf" ] && found="${found} windsurf"
    [ -d "$HOME/.copilot" ] && found="${found} copilot"
    [ -d "$HOME/.gemini" ] && found="${found} gemini"
  else
    [ -d "$PWD/.agents" ] && found="${found} agents"
    [ -d "$PWD/.claude" ] && found="${found} claude"
    [ -d "$PWD/.cursor" ] && found="${found} cursor"
    [ -d "$PWD/.codex" ] && found="${found} codex"
    [ -d "$PWD/.opencode" ] && found="${found} opencode"
    [ -d "$PWD/.windsurf" ] && found="${found} windsurf"
    [ -d "$PWD/.github/skills" ] && found="${found} copilot"
    [ -d "$PWD/.gemini" ] && found="${found} gemini"
  fi

  found="${found# }"
  if [ -z "$found" ]; then
    found="agents"
  fi
  printf '%s' "$found"
}

expand_agents() {
  local raw="$1"
  local scope="$2"
  local item=""
  local normalized=""
  local expanded=""
  local IFS=","

  for item in $raw; do
    item="$(printf '%s' "$item" | tr -d '[:space:]')"
    [ -z "$item" ] && continue
    normalized="$(normalize_agent "$item")"
    case "$normalized" in
      all)
        expanded="${expanded} agents claude cursor codex opencode windsurf copilot gemini"
        ;;
      detected)
        expanded="${expanded} $(detect_agents "$scope")"
        ;;
      *)
        expanded="${expanded} ${normalized}"
        ;;
    esac
  done

  local unique=""
  local seen=""
  local IFS=" "
  for item in $expanded; do
    case " $seen " in
      *" $item "*) ;;
      *)
        seen="$seen $item"
        unique="${unique} ${item}"
        ;;
    esac
  done
  printf '%s' "${unique# }"
}

prompt_missing_options() {
  if [ -z "$SKILL" ]; then
    if ! is_interactive; then
      printf 'Error: --skill is required in non-interactive mode.\n\n' >&2
      print_usage >&2
      exit 1
    fi

    printf '\nSelect ONE skill to install (mutually exclusive):\n' >/dev/tty
    printf '  1) satisfy-sentrux       (Language-agnostic: TS, Python, Go, Java, C#, polyglot)\n' >/dev/tty
    printf '  2) satisfy-sentrux-rust  (Rust-specialized + idiomatic Rust guardrails)\n' >/dev/tty
    local skill_choice
    skill_choice="$(prompt_tty 'Enter choice [1-2]: ')"
    case "$skill_choice" in
      1|satisfy-sentrux)
        SKILL="satisfy-sentrux"
        ;;
      2|satisfy-sentrux-rust)
        SKILL="satisfy-sentrux-rust"
        ;;
      *)
        printf 'Error: invalid selection "%s".\n' "$skill_choice" >&2
        exit 1
        ;;
    esac

    if [ -z "$CUSTOM_DIR" ] && [ -z "$AGENTS_RAW" ]; then
      printf '\nSelect target agent harness(es) (comma-separated, e.g. 1,2):\n' >/dev/tty
      printf '  1) Antigravity / Universal (.agents/skills) [default]\n' >/dev/tty
      printf '  2) Claude Code             (.claude/skills)\n' >/dev/tty
      printf '  3) Cursor                  (.cursor/skills)\n' >/dev/tty
      printf '  4) OpenAI Codex            (.codex/skills)\n' >/dev/tty
      printf '  5) OpenCode                (.opencode/skills)\n' >/dev/tty
      printf '  6) Windsurf                (.windsurf/skills)\n' >/dev/tty
      printf '  7) GitHub Copilot          (.github/skills)\n' >/dev/tty
      printf '  8) Gemini CLI              (.gemini/skills)\n' >/dev/tty
      printf '  9) Auto-detect existing harnesses\n' >/dev/tty
      printf ' 10) Custom directory\n' >/dev/tty

      local agent_choice
      agent_choice="$(prompt_tty 'Enter choice(s) [1]: ')"
      [ -z "$agent_choice" ] && agent_choice="1"

      local part=""
      local IFS=","
      for part in $agent_choice; do
        part="$(printf '%s' "$part" | tr -d '[:space:]')"
        case "$part" in
          1) AGENTS_RAW="${AGENTS_RAW:+${AGENTS_RAW},}agents" ;;
          2) AGENTS_RAW="${AGENTS_RAW:+${AGENTS_RAW},}claude" ;;
          3) AGENTS_RAW="${AGENTS_RAW:+${AGENTS_RAW},}cursor" ;;
          4) AGENTS_RAW="${AGENTS_RAW:+${AGENTS_RAW},}codex" ;;
          5) AGENTS_RAW="${AGENTS_RAW:+${AGENTS_RAW},}opencode" ;;
          6) AGENTS_RAW="${AGENTS_RAW:+${AGENTS_RAW},}windsurf" ;;
          7) AGENTS_RAW="${AGENTS_RAW:+${AGENTS_RAW},}copilot" ;;
          8) AGENTS_RAW="${AGENTS_RAW:+${AGENTS_RAW},}gemini" ;;
          9) AGENTS_RAW="${AGENTS_RAW:+${AGENTS_RAW},}detected" ;;
          10)
            CUSTOM_DIR="$(prompt_tty 'Enter custom skills parent directory: ')"
            if [ -z "$CUSTOM_DIR" ]; then
              printf 'Error: custom directory cannot be empty.\n' >&2
              exit 1
            fi
            ;;
          *)
            AGENTS_RAW="${AGENTS_RAW:+${AGENTS_RAW},}${part}"
            ;;
        esac
      done
    fi

    if [ -z "$CUSTOM_DIR" ] && [ -z "$SCOPE" ]; then
      printf '\nSelect installation scope:\n' >/dev/tty
      printf '  1) Project (current directory: %s) [default]\n' "$PWD" >/dev/tty
      printf '  2) Global  (home directory: %s)\n' "$HOME" >/dev/tty
      local scope_choice
      scope_choice="$(prompt_tty 'Enter choice [1-2, default 1]: ')"
      case "$scope_choice" in
        ""|1|local|project) SCOPE="project" ;;
        2|global)           SCOPE="global" ;;
        *)
          printf 'Error: invalid scope "%s".\n' "$scope_choice" >&2
          exit 1
          ;;
      esac
    fi
  fi

  [ -z "$SCOPE" ] && SCOPE="project"
  if [ -z "$CUSTOM_DIR" ] && [ -z "$AGENTS_RAW" ]; then
    AGENTS_RAW="agents"
  fi
}

fetch_skill_source() {
  local skill="$1"
  local script_file="${BASH_SOURCE[0]:-}"

  if [ "$FORCE_REMOTE" -eq 0 ] && [ -n "$script_file" ] && [ -f "$script_file" ]; then
    local script_dir
    script_dir="$(cd "$(dirname "$script_file")" && pwd)"
    if [ -f "${script_dir}/skills/${skill}/SKILL.md" ]; then
      printf '%s/skills/%s' "$script_dir" "$skill"
      return 0
    fi
  fi

  TMP_DIR="$(mktemp -d)"
  local archive_url="https://github.com/${REPO_OWNER}/${REPO_NAME}/archive/${REF}.tar.gz"
  printf 'Downloading %s (%s) from GitHub...\n' "$skill" "$REF" >&2

  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$archive_url" | tar -xz -C "$TMP_DIR"
  elif command -v wget >/dev/null 2>&1; then
    wget -qO- "$archive_url" | tar -xz -C "$TMP_DIR"
  else
    printf 'Error: curl or wget is required to download skills.\n' >&2
    exit 1
  fi

  local found_skill_md
  found_skill_md="$(find "$TMP_DIR" -maxdepth 4 -type f -path "*/skills/${skill}/SKILL.md" | head -n 1)"
  if [ -z "$found_skill_md" ]; then
    printf 'Error: could not locate skills/%s/SKILL.md in %s.\n' "$skill" "$archive_url" >&2
    exit 1
  fi

  dirname "$found_skill_md"
}

install_to_dir() {
  local source_dir="$1"
  local target_parent="${2%/}"
  local skill="$3"
  local sibling
  sibling="$(sibling_skill "$skill")"
  local dest="${target_parent}/${skill}"
  local conflict="${target_parent}/${sibling}"

  if [ -d "$conflict" ]; then
    printf 'Warning: conflicting mutually-exclusive skill "%s" found at %s\n' "$sibling" "$conflict"
    if [ "$REPLACE_CONFLICT" -eq 1 ]; then
      if [ "$DRY_RUN" -eq 1 ]; then
        printf '[dry-run] Would remove %s\n' "$conflict"
      else
        rm -rf "$conflict"
        printf 'Removed conflicting skill: %s\n' "$conflict"
      fi
    elif is_interactive && [ "$DRY_RUN" -eq 0 ]; then
      local ans
      ans="$(prompt_tty "Remove conflicting skill ${sibling}? [y/N]: ")"
      case "$ans" in
        y|Y|yes|YES)
          rm -rf "$conflict"
          printf 'Removed conflicting skill: %s\n' "$conflict"
          ;;
        *)
          printf 'Kept %s (warning: do not enable both skills simultaneously).\n' "$conflict"
          ;;
      esac
    else
      printf 'Note: re-run with --replace to remove %s.\n' "$conflict"
    fi
  fi

  if [ "$DRY_RUN" -eq 1 ]; then
    printf '[dry-run] Would install %s -> %s\n' "$skill" "$dest"
    return 0
  fi

  mkdir -p "$target_parent"
  rm -rf "$dest"
  cp -R "$source_dir" "$dest"

  if [ ! -f "${dest}/SKILL.md" ]; then
    printf 'Error: verification failed; %s/SKILL.md missing after install.\n' "$dest" >&2
    exit 1
  fi

  printf 'Installed %s -> %s\n' "$skill" "$dest"
}

parse_args() {
  while [ "$#" -gt 0 ]; do
    case "$1" in
      -s|--skill)
        [ "$#" -lt 2 ] && { printf 'Error: %s requires an argument.\n' "$1" >&2; exit 1; }
        SKILL="$2"
        shift 2
        ;;
      --skill=*)
        SKILL="${1#--skill=}"
        shift
        ;;
      -a|--agent)
        [ "$#" -lt 2 ] && { printf 'Error: %s requires an argument.\n' "$1" >&2; exit 1; }
        AGENTS_RAW="${AGENTS_RAW:+${AGENTS_RAW},}$2"
        shift 2
        ;;
      --agent=*)
        AGENTS_RAW="${AGENTS_RAW:+${AGENTS_RAW},}${1#--agent=}"
        shift
        ;;
      -g|--global)
        SCOPE="global"
        shift
        ;;
      -l|--local|--project)
        SCOPE="project"
        shift
        ;;
      -d|--dir)
        [ "$#" -lt 2 ] && { printf 'Error: %s requires an argument.\n' "$1" >&2; exit 1; }
        CUSTOM_DIR="$2"
        shift 2
        ;;
      --dir=*)
        CUSTOM_DIR="${1#--dir=}"
        shift
        ;;
      --ref)
        [ "$#" -lt 2 ] && { printf 'Error: %s requires an argument.\n' "$1" >&2; exit 1; }
        REF="$2"
        shift 2
        ;;
      --ref=*)
        REF="${1#--ref=}"
        shift
        ;;
      --replace)
        REPLACE_CONFLICT=1
        shift
        ;;
      --remote)
        FORCE_REMOTE=1
        shift
        ;;
      --dry-run)
        DRY_RUN=1
        shift
        ;;
      -h|--help)
        print_usage
        exit 0
        ;;
      *)
        printf 'Error: unknown option "%s".\n\n' "$1" >&2
        print_usage >&2
        exit 1
        ;;
    esac
  done
}

main() {
  parse_args "$@"
  prompt_missing_options
  validate_skill "$SKILL"

  local target_dirs=()
  if [ -n "$CUSTOM_DIR" ]; then
    target_dirs+=("$CUSTOM_DIR")
  else
    local expanded_agents
    expanded_agents="$(expand_agents "$AGENTS_RAW" "$SCOPE")"
    local agent=""
    for agent in $expanded_agents; do
      target_dirs+=("$(resolve_agent_dir "$agent" "$SCOPE")")
    done
  fi

  local source_dir=""
  if [ "$DRY_RUN" -eq 0 ]; then
    source_dir="$(fetch_skill_source "$SKILL")"
  fi

  local dir=""
  for dir in "${target_dirs[@]}"; do
    install_to_dir "$source_dir" "$dir" "$SKILL"
  done
}

main "$@"
