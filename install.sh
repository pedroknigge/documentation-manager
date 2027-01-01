#!/usr/bin/env bash
# documentation-manager skill installer — v2.6 (idempotent)
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/pedroknigge/documentation-manager/main/install.sh | bash
# Or, from a local clone:
#   ./install.sh
#   ./install.sh --uninstall
#
# Since v2.6.0 the runtime CLI (audit-claims.sh, ci-surface.sh, detect-*,
# survey-docs.sh, dashboard) lives INSIDE the skill tree
# (skills/documentation-manager/scripts/), so `npx skills add` ships it too.
# There is no scripts/ wipe problem anymore and no per-file copy list.
# This installer only mirrors the whole skill folder to extra agent homes
# (Gemini / Antigravity / Grok, Codex pointer) that `npx skills add` does not
# cover, and provides --uninstall. It always writes ~/.agents/skills, which
# fx (Vercel) reads. Detect fx via ~/.fx or `fx` on PATH; do not also copy
# into ~/.fx/skills — duplicate skill names make $documentation-manager load
# neither copy.
#
# Remote installs make ONE shallow clone, then delete it on exit. Pin a tag:
#   DOCUMENTATION_MANAGER_REF=v2.6.0 ./install.sh
#
# Primary install stays: npx skills add pedroknigge/documentation-manager

set -euo pipefail

REPO="${DOCUMENTATION_MANAGER_REPO:-https://github.com/pedroknigge/documentation-manager}"
SKILL_NAME="documentation-manager"
SKILL_REL="skills/${SKILL_NAME}"
BEGIN_MARKER="<!-- BEGIN documentation-manager skill -->"
END_MARKER="<!-- END documentation-manager skill -->"

UNINSTALL=0
if [[ "${1:-}" == "--uninstall" ]]; then
  UNINSTALL=1
fi

cyan()  { printf "\033[36m%s\033[0m\n" "$1"; }
green() { printf "\033[32m%s\033[0m\n" "$1"; }
yellow(){ printf "\033[33m%s\033[0m\n" "$1"; }

SCRIPT_DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || true)"
SRC_ROOT=""
SRC=""

cleanup_src() {
  if [[ -n "${SRC_ROOT:-}" && -d "${SRC_ROOT}" ]]; then
    rm -rf "${SRC_ROOT}"
  fi
}
trap cleanup_src EXIT

have_local() {
  [[ -n "${SCRIPT_DIR}" && -f "${SCRIPT_DIR}/${SKILL_REL}/SKILL.md" ]]
}

# Resolve the skill tree ONCE. A remote install makes one shallow clone for
# every destination home, then deletes it on exit.
resolve_source() {
  if have_local; then
    SRC="${SCRIPT_DIR}/${SKILL_REL}"
    return 0
  fi
  SRC_ROOT="$(mktemp -d)"
  local ref="${DOCUMENTATION_MANAGER_REF:-main}"
  git clone --quiet --depth 1 --branch "$ref" "$REPO" "$SRC_ROOT" \
    || { echo "ERROR: could not clone $REPO at $ref (no network or bad ref?)" >&2; return 1; }
  SRC="${SRC_ROOT}/${SKILL_REL}"
  [[ -f "$SRC/SKILL.md" ]] || { echo "ERROR: clone has no skill tree at $SKILL_REL" >&2; return 1; }
}

# Copy the ONE skill tree (SKILL.md + references/ + scripts/) into destination.
# Stage first, verify, then swap. A failed copy leaves the previous install intact.
install_skill_tree() {
  local dest_parent="$1"
  local dest="${dest_parent}/${SKILL_NAME}"
  local stage="${dest_parent}/.${SKILL_NAME}.tmp.$$"
  local old="${dest_parent}/.${SKILL_NAME}.old.$$"

  [[ -n "$SRC" ]] || { echo "ERROR: skill source not resolved" >&2; return 1; }
  mkdir -p "$dest_parent"
  rm -rf "$stage" "$old"
  mkdir -p "$stage"
  if command -v rsync >/dev/null 2>&1; then
    rsync -a "${SRC}/" "$stage/"
  else
    cp -Rp "${SRC}/." "$stage/"
  fi
  if [[ ! -f "$stage/SKILL.md" || ! -x "$stage/scripts/audit-claims.sh" ]]; then
    rm -rf "$stage"
    echo "ERROR: incomplete install at $dest" >&2
    return 1
  fi

  if [[ -d "$dest" ]]; then
    mv "$dest" "$old" || { rm -rf "$stage"; return 1; }
  fi
  if ! mv "$stage" "$dest"; then
    [[ -d "$old" ]] && mv "$old" "$dest"
    rm -rf "$stage"
    return 1
  fi
  [[ -d "$old" ]] && rm -rf "$old"
  echo "$dest"
}

remove_skill_tree() {
  local dest_parent="$1"
  local dest="${dest_parent}/${SKILL_NAME}"
  if [[ -d "$dest" ]]; then
    rm -rf "$dest"
    rmdir "$dest_parent" 2>/dev/null || true
    return 0
  fi
  return 1
}

strip_block() {
  local file="$1"
  [[ -f "$file" ]] || return 0
  local tmp
  tmp="$(mktemp)"
  # One pass: remove the marked block, preserve leading lines/blanks, trim
  # trailing blank lines. (The old two-awk pipeline deleted leading blanks.)
  awk -v b="$BEGIN_MARKER" -v e="$END_MARKER" '
    $0 == b { skip = 1; next }
    $0 == e { skip = 0; next }
    skip { next }
    { lines[++n] = $0 }
    END {
      while (n > 0 && lines[n] ~ /^[[:space:]]*$/) { n-- }
      for (i = 1; i <= n; i++) print lines[i]
    }
  ' "$file" > "$tmp" && mv "$tmp" "$file"
  rm -f "$tmp"
}

codex_pointer_block() {
  cat <<'EOF'
# documentation-manager skill

Install location (full skill + templates + runtime scripts): `~/.agents/skills/documentation-manager/`

Use when bootstrapping or updating project docs, or documenting a feature/module:
create/maintain `AGENTS.md` (or `agents.md`) + `docs/`, ADRs, roadmap, and
`docs/features/<slug>/`.

Slash / invoke: `/documentation-manager`

If the skill folder is missing, re-run the installer or:
`npx skills add pedroknigge/documentation-manager`
EOF
}

fx_present() {
  command -v fx >/dev/null 2>&1 || [[ -d "${HOME}/.fx" ]]
}

installed_any=0
removed_any=0

if [[ "$UNINSTALL" -eq 1 ]]; then
  cyan "→ documentation-manager skill uninstaller"
else
  cyan "→ documentation-manager skill installer (v2.6 — mirrors the npx skill to extra agent homes)"
  resolve_source || exit 1
fi

# ─── Claude Code ──────────────────────────────────────────────────────────────
if command -v claude >/dev/null 2>&1 || [[ -d "${HOME}/.claude" ]]; then
  parent="${HOME}/.claude/skills"
  if [[ "$UNINSTALL" -eq 1 ]]; then
    if remove_skill_tree "$parent"; then
      green "✓ Removed from Claude Code  → ${parent}/${SKILL_NAME}"
      removed_any=1
    fi
  else
    path="$(install_skill_tree "$parent")"
    green "✓ Installed for Claude Code  → $path"
    installed_any=1
  fi
fi

# ─── Grok Build (user) ────────────────────────────────────────────────────────
if command -v grok >/dev/null 2>&1 || [[ -d "${HOME}/.grok" ]]; then
  parent="${HOME}/.grok/skills"
  if [[ "$UNINSTALL" -eq 1 ]]; then
    if remove_skill_tree "$parent"; then
      green "✓ Removed from Grok Build (user) → ${parent}/${SKILL_NAME}"
      removed_any=1
    fi
  else
    path="$(install_skill_tree "$parent")"
    green "✓ Installed for Grok Build (user) → $path"
    installed_any=1
  fi
fi

# ─── Gemini CLI (+ Antigravity / config if those parents already exist) ───────
if command -v gemini >/dev/null 2>&1 || [[ -d "${HOME}/.gemini" ]]; then
  gemini_parents=("${HOME}/.gemini/skills")
  if [[ "$UNINSTALL" -eq 1 ]]; then
    gemini_parents+=("${HOME}/.gemini/config/skills")
    gemini_parents+=("${HOME}/.gemini/antigravity/skills")
  else
    [[ -d "${HOME}/.gemini/config/skills" ]] && gemini_parents+=("${HOME}/.gemini/config/skills")
    [[ -d "${HOME}/.gemini/antigravity/skills" ]] && gemini_parents+=("${HOME}/.gemini/antigravity/skills")
  fi
  for parent in "${gemini_parents[@]}"; do
    if [[ "$UNINSTALL" -eq 1 ]]; then
      if remove_skill_tree "$parent"; then
        green "✓ Removed from Gemini         → ${parent}/${SKILL_NAME}"
        removed_any=1
      fi
    else
      path="$(install_skill_tree "$parent")"
      green "✓ Installed for Gemini         → $path"
      installed_any=1
    fi
  done
fi

# ─── Open agent skills path (~/.agents/skills) ────────────────────────────────
if [[ "$UNINSTALL" -eq 1 ]]; then
  if remove_skill_tree "${HOME}/.agents/skills"; then
    green "✓ Removed from ~/.agents/skills → ${HOME}/.agents/skills/${SKILL_NAME}"
    removed_any=1
  fi
else
  # Always install here so Codex pointer + multi-agent discovery work.
  # fx reads this root (and project .agents/skills); it does not read
  # ~/.claude/skills or other legacy host folders as of 0.0.21.
  path="$(install_skill_tree "${HOME}/.agents/skills")"
  green "✓ Installed for agents path     → $path"
  installed_any=1
fi

# ─── fx (Vercel) ──────────────────────────────────────────────────────────────
# No extra copy: fx loads ~/.agents/skills. A second tree under ~/.fx/skills
# would make $documentation-manager load neither skill.
if fx_present; then
  if [[ "$UNINSTALL" -eq 1 ]]; then
    green "✓ fx reads ~/.agents/skills     → removed with the agents path above"
  else
    green "✓ Detected fx                   → ${HOME}/.agents/skills/${SKILL_NAME} (invoke with \$documentation-manager)"
  fi
fi

# ─── Codex CLI pointer ────────────────────────────────────────────────────────
if command -v codex >/dev/null 2>&1 || [[ -d "${HOME}/.codex" ]]; then
  target="${HOME}/.codex/AGENTS.md"
  mkdir -p "$(dirname "$target")"
  touch "$target"
  strip_block "$target"

  if [[ "$UNINSTALL" -eq 1 ]]; then
    green "✓ Removed Codex AGENTS.md block → $target"
    removed_any=1
  else
    {
      [[ -s "$target" ]] && echo ""
      echo "$BEGIN_MARKER"
      codex_pointer_block
      echo "$END_MARKER"
    } >> "$target"
    green "✓ Updated Codex AGENTS.md   → $target"
    installed_any=1
  fi
fi

# ─── Summary ──────────────────────────────────────────────────────────────────
if [[ "$UNINSTALL" -eq 1 ]]; then
  if [[ "$removed_any" -eq 0 ]]; then
    yellow "Nothing to remove — no install found."
    exit 0
  fi
  cyan "→ Done. documentation-manager has been removed."
  exit 0
fi

if [[ "$installed_any" -eq 0 ]]; then
  yellow "No supported agent path detected."
  yellow "Primary install: npx skills add pedroknigge/documentation-manager"
  exit 1
fi

if fx_present; then
  cyan "→ Done. Invoke with /documentation-manager (fx: \$documentation-manager)"
else
  cyan "→ Done. Invoke with /documentation-manager"
fi
cyan "  Update anytime by re-running this script or npx skills add. Uninstall: ./install.sh --uninstall"
