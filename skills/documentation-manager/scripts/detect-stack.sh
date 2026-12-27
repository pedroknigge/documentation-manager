#!/usr/bin/env bash
# detect-stack.sh — filesystem stack signals for Documentation Manager polyglot MVP (v2.1)
# Usage: detect-stack.sh [consumer-repo-root]
# Prints space-separated primary tokens: node-ts python go
# If none match: unknown
# Cargo.toml / rust-toolchain is a stronger language SSOT than a secondary
# package.json. Rust is not an MVP token — emit unknown (or remaining MVP
# tokens) plus a stderr gap note. Do not invent a rust token.
# Gradle (build.gradle, build.gradle.kts, settings.gradle, settings.gradle.kts)
# and Maven (pom.xml) are not MVP tokens. Do not invent a jvm token. When no
# other primary matches, stdout stays unknown, plus a stderr gap note that
# names gradle or maven. Those root files skip the nested-manifest probe.
# Exit 0 always when root is readable (unknown is valid).
set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/nested-manifest-probe.sh
source "$SCRIPT_DIR/lib/nested-manifest-probe.sh"

ROOT="${1:-.}"
if [[ ! -d "$ROOT" ]]; then
  echo "detect-stack: not a directory: $ROOT" >&2
  exit 2
fi

# Resolve to absolute for stable tests
ROOT="$(cd -P "$ROOT" && pwd)"

tokens=()

has_node=0
has_python=0
has_go=0
has_cargo=0
has_strong_node=0
has_gradle=0
has_maven=0

if [[ -f "$ROOT/package.json" ]] \
  || [[ -f "$ROOT/tsconfig.json" ]] \
  || [[ -f "$ROOT/pnpm-workspace.yaml" ]] \
  || [[ -f "$ROOT/yarn.lock" ]] \
  || [[ -f "$ROOT/package-lock.json" ]] \
  || [[ -f "$ROOT/app/page.tsx" ]] \
  || [[ -f "$ROOT/src/app/page.tsx" ]]; then
  has_node=1
fi

if [[ -f "$ROOT/pyproject.toml" ]] \
  || [[ -f "$ROOT/setup.py" ]] \
  || [[ -f "$ROOT/setup.cfg" ]] \
  || [[ -f "$ROOT/requirements.txt" ]] \
  || [[ -f "$ROOT/Pipfile" ]] \
  || [[ -f "$ROOT/poetry.lock" ]]; then
  has_python=1
fi

# Python package under src/*/ with __init__.py (common src layout)
if [[ "$has_python" -eq 0 ]] && [[ -d "$ROOT/src" ]]; then
  shopt -s nullglob
  init_files=("$ROOT"/src/*/__init__.py)
  [[ ${#init_files[@]} -gt 0 ]] && has_python=1
  shopt -u nullglob
fi

# Go: go.mod or go.work is authoritative. Do not treat orphan go.sum or
# generic cmd/+internal/ dirs alone (common layout names outside Go).
# Root go.work is the same MVP token as go.mod (workspace, no root module).
if [[ -f "$ROOT/go.mod" ]] || [[ -f "$ROOT/go.work" ]]; then
  has_go=1
fi

# Cargo-primary: root Cargo.toml or rust-toolchain. Stronger language SSOT
# than a lone tooling package.json. Not an MVP token (see gap note).
if [[ -f "$ROOT/Cargo.toml" ]] \
  || [[ -f "$ROOT/rust-toolchain" ]] \
  || [[ -f "$ROOT/rust-toolchain.toml" ]]; then
  has_cargo=1
fi

# Strong Node (co-primary): workspace manifests, not a secondary package.json.
if [[ -f "$ROOT/pnpm-workspace.yaml" ]]; then
  has_strong_node=1
elif [[ -f "$ROOT/package.json" ]] && grep -q '"workspaces"' "$ROOT/package.json"; then
  has_strong_node=1
fi

# JVM root: gap signal only. Not an MVP token (no jvm). Skips the nested probe
# via nested_probe_root_has_manifest.
if [[ -f "$ROOT/build.gradle" || -f "$ROOT/build.gradle.kts" \
  || -f "$ROOT/settings.gradle" || -f "$ROOT/settings.gradle.kts" ]]; then
  has_gradle=1
fi
if [[ -f "$ROOT/pom.xml" ]]; then
  has_maven=1
fi

# Bounded nested probe when root has no manifest/workspace (#56, Approach A).
if ! nested_probe_root_has_manifest "$ROOT"; then
  nested_probe_collect "$ROOT"
  local_rel=""
  for local_rel in "${NESTED_PROBE_PATHS[@]}"; do
    nd="$ROOT/$local_rel"
    [[ -f "$nd/package.json" || -f "$nd/tsconfig.json" || -f "$nd/yarn.lock" \
      || -f "$nd/package-lock.json" ]] && has_node=1
    [[ -f "$nd/pyproject.toml" || -f "$nd/setup.py" || -f "$nd/setup.cfg" \
      || -f "$nd/requirements.txt" || -f "$nd/Pipfile" \
      || -f "$nd/poetry.lock" ]] && has_python=1
    [[ -f "$nd/go.mod" ]] && has_go=1
  done
fi

# Cargo-primary + secondary Node must not emit node-ts (false primary).
# Strong Node stays — mixed-with-gap (MVP token + rust stderr note).
if [[ "$has_node" -eq 1 ]]; then
  if [[ "$has_cargo" -eq 1 && "$has_strong_node" -eq 0 ]]; then
    :
  else
    tokens+=("node-ts")
  fi
fi
[[ "$has_python" -eq 1 ]] && tokens+=("python")
[[ "$has_go" -eq 1 ]] && tokens+=("go")

if [[ "$has_cargo" -eq 1 ]]; then
  echo "detect-stack: gap: rust present; not an MVP token" >&2
fi
if [[ "$has_gradle" -eq 1 ]]; then
  echo "detect-stack: gap: gradle present; not an MVP token" >&2
fi
if [[ "$has_maven" -eq 1 ]]; then
  echo "detect-stack: gap: maven present; not an MVP token" >&2
fi

if [[ ${#tokens[@]} -eq 0 ]]; then
  echo "unknown"
  exit 0
fi

# Multi-stack: emit primary tokens space-separated (announce as Stack: mixed).
# Do not invent a separate "mixed" token that would break single-stack greps.
printf '%s\n' "${tokens[*]}"
exit 0
