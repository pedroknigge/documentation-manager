#!/usr/bin/env bash
# install-smoke.sh — idempotent install + uninstall with fake HOME
set -euo pipefail

ROOT="$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INSTALL_SH="$ROOT/install.sh"
SKILL_SRC="$ROOT/skills/documentation-manager/SKILL.md"

[[ -f "$INSTALL_SH" ]] || { echo "ERROR: install.sh missing"; exit 1; }
[[ -f "$SKILL_SRC" ]] || { echo "ERROR: skill source missing"; exit 1; }
chmod +x "$INSTALL_SH" "$ROOT/scripts/validate-skill.sh" 2>/dev/null || true

echo "→ Running installer smoke test..."

TMPDIR=$(mktemp -d)
trap 'rm -rf "$TMPDIR"' EXIT
FAKE_HOME="$TMPDIR/fakehome"
mkdir -p "$FAKE_HOME/.grok" "$FAKE_HOME/.claude" "$FAKE_HOME/.codex" "$FAKE_HOME/.agents" \
  "$FAKE_HOME/.gemini/config/skills" "$FAKE_HOME/.gemini/antigravity/skills"
# Existing Codex notes with leading blank lines must survive install/re-run/uninstall.
printf '\n\n# Existing codex notes\nKeep me\n' > "$FAKE_HOME/.codex/AGENTS.md"
cp "$FAKE_HOME/.codex/AGENTS.md" "$TMPDIR/codex-prefix.expected"

echo "→ First install"
HOME="$FAKE_HOME" bash "$INSTALL_SH" 2>&1 | cat

for path in \
  "$FAKE_HOME/.grok/skills/documentation-manager/SKILL.md" \
  "$FAKE_HOME/.claude/skills/documentation-manager/SKILL.md" \
  "$FAKE_HOME/.gemini/skills/documentation-manager/SKILL.md" \
  "$FAKE_HOME/.gemini/skills/documentation-manager/scripts/audit-claims.sh" \
  "$FAKE_HOME/.gemini/config/skills/documentation-manager/SKILL.md" \
  "$FAKE_HOME/.gemini/config/skills/documentation-manager/scripts/audit-claims.sh" \
  "$FAKE_HOME/.gemini/antigravity/skills/documentation-manager/SKILL.md" \
  "$FAKE_HOME/.gemini/antigravity/skills/documentation-manager/scripts/audit-claims.sh" \
  "$FAKE_HOME/.agents/skills/documentation-manager/SKILL.md" \
  "$FAKE_HOME/.agents/skills/documentation-manager/references/modes.md" \
  "$FAKE_HOME/.agents/skills/documentation-manager/references/skill-discovery.md" \
  "$FAKE_HOME/.agents/skills/documentation-manager/references/plan-template.md" \
  "$FAKE_HOME/.agents/skills/documentation-manager/references/living-claims.md" \
  "$FAKE_HOME/.agents/skills/documentation-manager/references/prototype-to-production.md" \
  "$FAKE_HOME/.agents/skills/documentation-manager/scripts/generate-docs-dashboard.sh" \
  "$FAKE_HOME/.agents/skills/documentation-manager/scripts/audit-claims.sh" \
  "$FAKE_HOME/.agents/skills/documentation-manager/scripts/detect-stack.sh" \
  "$FAKE_HOME/.agents/skills/documentation-manager/scripts/detect-packages.sh" \
  "$FAKE_HOME/.agents/skills/documentation-manager/scripts/survey-docs.sh"
do
  [[ -f "$path" ]] || { echo "FAIL: missing $path"; exit 1; }
done

for script in audit-claims.sh ci-surface.sh detect-stack.sh detect-packages.sh survey-docs.sh generate-docs-dashboard.sh; do
  [[ -x "$FAKE_HOME/.agents/skills/documentation-manager/scripts/$script" ]] \
    || { echo "FAIL: not executable: $script"; exit 1; }
done

# Skill tree ships the runtime scripts natively (single source, no wipe problem)
[[ -f "$ROOT/skills/documentation-manager/scripts/audit-claims.sh" ]] || { echo "FAIL: missing skill-tree scripts/audit-claims.sh"; exit 1; }
[[ -f "$ROOT/.github/workflows/docs-audit.yml" ]] || { echo "FAIL: missing docs-audit workflow"; exit 1; }

grep -q "BEGIN documentation-manager skill" "$FAKE_HOME/.codex/AGENTS.md" \
  || { echo "FAIL: codex block missing"; exit 1; }
cmp -s "$TMPDIR/codex-prefix.expected" <(head -n 4 "$FAKE_HOME/.codex/AGENTS.md") \
  || { echo "FAIL: install altered leading blank lines/content of AGENTS.md"; exit 1; }

echo "✓ First install OK"

echo "→ Gemini official-only (no optional parents invented)"
FAKE_HOME_GEM="$TMPDIR/fakehome-gemini-only"
mkdir -p "$FAKE_HOME_GEM/.gemini" "$FAKE_HOME_GEM/.agents"
HOME="$FAKE_HOME_GEM" bash "$INSTALL_SH" 2>&1 | cat
[[ -x "$FAKE_HOME_GEM/.gemini/skills/documentation-manager/scripts/audit-claims.sh" ]] \
  || { echo "FAIL: missing Gemini official install + audit-claims.sh"; exit 1; }
[[ ! -e "$FAKE_HOME_GEM/.gemini/config" ]] \
  || { echo "FAIL: invented ~/.gemini/config when parent did not exist"; exit 1; }
[[ ! -e "$FAKE_HOME_GEM/.gemini/antigravity" ]] \
  || { echo "FAIL: invented ~/.gemini/antigravity when parent did not exist"; exit 1; }
echo "✓ Gemini official-only OK"

echo "→ No-local-clone install path (git clone fallback)"
RAW="$TMPDIR/raw"
mkdir -p "$RAW"
cp -R "$ROOT/skills" "$RAW/skills"
( cd "$RAW" && git init -q -b main && git add -A && git -c user.email=smoke@local -c user.name=smoke commit -qm smoke )
INSTALLER="$TMPDIR/installer"
mkdir -p "$INSTALLER"
cp "$INSTALL_SH" "$INSTALLER/install.sh"
FAKE_HOME_RAW="$TMPDIR/fakehome-raw"
mkdir -p "$FAKE_HOME_RAW/.claude" "$FAKE_HOME_RAW/.agents"
(
  cd "$INSTALLER"
  HOME="$FAKE_HOME_RAW" DOCUMENTATION_MANAGER_REPO="file://${RAW}" bash "$INSTALLER/install.sh"
) 2>&1 | cat
for script in audit-claims.sh ci-surface.sh detect-stack.sh detect-packages.sh survey-docs.sh generate-docs-dashboard.sh; do
  raw_script="$FAKE_HOME_RAW/.agents/skills/documentation-manager/scripts/$script"
  [[ -x "$raw_script" ]] || { echo "FAIL: clone install missing executable $script"; exit 1; }
done
[[ -f "$FAKE_HOME_RAW/.agents/skills/documentation-manager/references/modes.md" ]] \
  || { echo "FAIL: clone install missing references"; exit 1; }
echo "✓ Clone fallback install path OK"

echo "→ Clone fallback cleans its temp tree (no leaked clones)"
LEAKBIN="$TMPDIR/leak-bin"
LEAKTMP="$TMPDIR/leak-tmp"
mkdir -p "$LEAKBIN" "$LEAKTMP" "$TMPDIR/fakehome-leak/.claude"
cat > "$LEAKBIN/mktemp" <<'EOF'
#!/usr/bin/env bash
if [[ "${1:-}" == "-d" ]]; then
  exec /usr/bin/mktemp -d "${MKTMP_BASE:?}/tmp.XXXXXX"
fi
exec /usr/bin/mktemp
EOF
chmod +x "$LEAKBIN/mktemp"
HOME="$TMPDIR/fakehome-leak" PATH="$LEAKBIN:$PATH" MKTMP_BASE="$LEAKTMP" \
  DOCUMENTATION_MANAGER_REPO="file://${RAW}" bash "$INSTALL_SH" >/dev/null 2>&1
LEAKS=$(find "$LEAKTMP" -mindepth 1 -maxdepth 1 | wc -l | tr -d ' ')
[[ "$LEAKS" -eq 0 ]] || { echo "FAIL: installer leaked $LEAKS temp tree(s)"; exit 1; }
[[ -f "$TMPDIR/fakehome-leak/.claude/skills/documentation-manager/SKILL.md" ]] \
  || { echo "FAIL: leak check install missing SKILL.md"; exit 1; }
echo "✓ Clone fallback leaves no temp tree"

echo "→ Re-run (idempotent)"
HOME="$FAKE_HOME" bash "$INSTALL_SH" 2>&1 | cat
COUNT=$(grep -c "BEGIN documentation-manager skill" "$FAKE_HOME/.codex/AGENTS.md" || true)
[[ "$COUNT" -eq 1 ]] || { echo "FAIL: codex block duplicated ($COUNT)"; exit 1; }
cmp -s "$TMPDIR/codex-prefix.expected" <(head -n 4 "$FAKE_HOME/.codex/AGENTS.md") \
  || { echo "FAIL: re-run altered leading blank lines/content of AGENTS.md"; exit 1; }
echo "✓ Idempotent OK"

echo "→ Uninstall"
HOME="$FAKE_HOME" bash "$INSTALL_SH" --uninstall 2>&1 | cat

[[ ! -e "$FAKE_HOME/.grok/skills/documentation-manager" ]] || { echo "FAIL: still present after uninstall"; exit 1; }
[[ ! -e "$FAKE_HOME/.gemini/skills/documentation-manager" ]] || { echo "FAIL: Gemini official still present after uninstall"; exit 1; }
[[ ! -e "$FAKE_HOME/.gemini/config/skills/documentation-manager" ]] || { echo "FAIL: Gemini config still present after uninstall"; exit 1; }
[[ ! -e "$FAKE_HOME/.gemini/antigravity/skills/documentation-manager" ]] || { echo "FAIL: Gemini antigravity still present after uninstall"; exit 1; }
grep -q "BEGIN documentation-manager skill" "$FAKE_HOME/.codex/AGENTS.md" 2>/dev/null \
  && { echo "FAIL: codex block still present"; exit 1; }
cmp -s "$TMPDIR/codex-prefix.expected" "$FAKE_HOME/.codex/AGENTS.md" \
  || { echo "FAIL: uninstall altered leading blank lines/content of AGENTS.md"; exit 1; }

echo "✓ Uninstall OK"

echo "→ fx-only home (~/.fx present, no other agent homes)"
FAKE_HOME_FX="$TMPDIR/fakehome-fx-dir"
mkdir -p "$FAKE_HOME_FX/.fx"
# Isolate PATH so a host CLI on the real machine cannot masquerade as this case.
FX_DIR_OUT=$(HOME="$FAKE_HOME_FX" PATH="/usr/bin:/bin" bash "$INSTALL_SH" 2>&1) || {
  echo "$FX_DIR_OUT"
  echo "FAIL: fx-only (.fx) install exited non-zero"
  exit 1
}
echo "$FX_DIR_OUT"
echo "$FX_DIR_OUT" | grep -q "Detected fx" \
  || { echo "FAIL: fx-only (.fx) install message did not mention fx"; exit 1; }
[[ -f "$FAKE_HOME_FX/.agents/skills/documentation-manager/SKILL.md" ]] \
  || { echo "FAIL: fx-only (.fx) missing ~/.agents/skills install"; exit 1; }
[[ ! -e "$FAKE_HOME_FX/.fx/skills" ]] \
  || { echo "FAIL: invented ~/.fx/skills (duplicate names break \$documentation-manager)"; exit 1; }
[[ ! -e "$FAKE_HOME_FX/.claude" && ! -e "$FAKE_HOME_FX/.grok" && ! -e "$FAKE_HOME_FX/.gemini" && ! -e "$FAKE_HOME_FX/.codex" ]] \
  || { echo "FAIL: fx-only (.fx) invented another agent home"; exit 1; }
HOME="$FAKE_HOME_FX" PATH="/usr/bin:/bin" bash "$INSTALL_SH" --uninstall >/dev/null
[[ ! -e "$FAKE_HOME_FX/.agents/skills/documentation-manager" ]] \
  || { echo "FAIL: fx-only (.fx) skill still present after uninstall"; exit 1; }
echo "✓ fx-only (.fx) OK"

echo "→ fx-only home (fx on PATH, no ~/.fx directory)"
FAKE_HOME_FX_PATH="$TMPDIR/fakehome-fx-path"
FX_BIN="$TMPDIR/fx-bin"
mkdir -p "$FAKE_HOME_FX_PATH" "$FX_BIN"
cat > "$FX_BIN/fx" <<'EOF'
#!/usr/bin/env bash
echo "fx-smoke-stub"
EOF
chmod +x "$FX_BIN/fx"
FX_PATH_OUT=$(HOME="$FAKE_HOME_FX_PATH" PATH="$FX_BIN:/usr/bin:/bin" bash "$INSTALL_SH" 2>&1) || {
  echo "$FX_PATH_OUT"
  echo "FAIL: fx-only (PATH) install exited non-zero"
  exit 1
}
echo "$FX_PATH_OUT"
echo "$FX_PATH_OUT" | grep -q "Detected fx" \
  || { echo "FAIL: fx-only (PATH) install message did not mention fx"; exit 1; }
[[ -f "$FAKE_HOME_FX_PATH/.agents/skills/documentation-manager/SKILL.md" ]] \
  || { echo "FAIL: fx-only (PATH) missing ~/.agents/skills install"; exit 1; }
[[ ! -e "$FAKE_HOME_FX_PATH/.fx" ]] \
  || { echo "FAIL: invented ~/.fx when only fx was on PATH"; exit 1; }
echo "✓ fx-only (PATH) OK"

echo ""
echo "✅ All smoke tests passed"
