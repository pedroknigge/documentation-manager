#!/usr/bin/env bash
# validate-skill.sh — structure + agentskills.io frontmatter sanity checks
set -euo pipefail

ROOT="$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SKILL_DIR="${1:-$ROOT/skills/documentation-manager}"
SKILL_FILE="$SKILL_DIR/SKILL.md"
NAME="documentation-manager"
MAX_LINES=500
MAX_DESC=1024

fail() { echo "FAIL: $*" >&2; exit 1; }
ok()   { echo "✓ $*"; }

echo "→ Validating $SKILL_DIR"

[[ -f "$SKILL_FILE" ]] || fail "SKILL.md not found: $SKILL_FILE"

IFS= read -r FIRST_LINE < "$SKILL_FILE" || true
[[ "$FIRST_LINE" == '---'* ]] || fail "Missing YAML frontmatter start (---)"

FM=$(awk 'BEGIN{n=0} /^---$/{n++; next} n==1{print} n==2{exit}' "$SKILL_FILE")

grep -q '^name:' <<< "$FM" || fail "Missing name:"
grep -q '^description:' <<< "$FM" || fail "Missing description:"

NAME_VAL=$(echo "$FM" | awk -F': *' '/^name:/{print $2; exit}' | tr -d '"' | tr -d "'")
[[ "$NAME_VAL" == "$NAME" ]] || fail "name '$NAME_VAL' != directory '$NAME'"
ok "name matches directory ($NAME)"

if grep -q 'version:' <<< "$FM"; then
  VER=$(echo "$FM" | awk -F'"' '/version:/{print $2; exit}')
  [[ -n "$VER" ]] || VER=$(echo "$FM" | awk -F"'" '/version:/{print $2; exit}')
  [[ -n "$VER" ]] || fail "version present but empty"
  ok "version: $VER"
  # >= 2.0.0
  grep -Eq '^[2-9]\.' <<< "$VER" || \
    fail "expected version >= 2.0.0, got $VER"
  ok "version is >= 2.0.0"
else
  fail "Missing version in frontmatter"
fi

DESC=$(echo "$FM" | awk '
  /^description:/{
    sub(/^description:[[:space:]]*/, "")
    if ($0 == ">" || $0 == "|" || $0 == ">-" || $0 == "|-") { grab=1; next }
    print $0
    grab=1
    next
  }
  grab && /^[a-zA-Z0-9_-]+:/ { exit }
  grab { print }
')
DESC_FLAT=$(echo "$DESC" | tr '\n' ' ' | sed 's/  */ /g' | sed 's/^ *//;s/ *$//')
DESC_LEN=${#DESC_FLAT}
[[ "$DESC_LEN" -gt 0 ]] || fail "description empty"
[[ "$DESC_LEN" -le "$MAX_DESC" ]] || fail "description length $DESC_LEN > $MAX_DESC"
ok "description length $DESC_LEN ≤ $MAX_DESC"
grep -q "^v${VER} —" <<< "$DESC_FLAT" || fail "description must start with v${VER} —"
ok "description starts with v${VER} —"

# Canonical version locations. History lives in CHANGELOG only; roadmap and
# adoption must not carry a competing "current version" header.
grep -q "v${VER}" "$ROOT/README.md" || fail "README.md missing v${VER}"
grep -q "## \[${VER}\]" "$ROOT/CHANGELOG.md" || fail "CHANGELOG.md missing [${VER}] section"
grep -q "skill version \*\*${VER}\*\*" "$ROOT/AGENTS.md" || fail "AGENTS.md missing skill version ${VER}"
if grep -qE 'Versión actual|Skill version \*\*' "$ROOT/docs/roadmap.md" "$ROOT/docs/adoption-matrix.md" 2>/dev/null; then
  fail "stale current-version header in docs/roadmap.md or docs/adoption-matrix.md"
fi
ok "version sync: README + AGENTS + CHANGELOG ($VER); no stale current-version headers"

LINES=$(wc -l < "$SKILL_FILE" | tr -d ' ')
[[ "$LINES" -le "$MAX_LINES" ]] || fail "SKILL.md has $LINES lines (max $MAX_LINES for progressive disclosure)"
ok "SKILL.md lines: $LINES ≤ $MAX_LINES"

for ref in \
  agents-md-template.md \
  adr-template.md \
  feature-readme-template.md \
  feature-cluster-template.md \
  architecture-template.md \
  modes.md \
  quality-checklist.md \
  status-taxonomy.md \
  audit-template.md \
  plan-template.md \
  arkgate-bridge.md \
  implementation-bridge.md \
  knowledge-dashboard.md \
  skill-discovery.md \
  team-governance.md \
  team-owners-template.md \
  team-approval-notes-template.md \
  living-claims.md \
  go-nogo-template.md \
  prototype-to-production.md \
  vibe-proof-bridge.md \
  pstack-bridge.md
do
  [[ -f "$SKILL_DIR/references/$ref" ]] || fail "Missing references/$ref"
done
ok "all references present (incl. bridges + dashboard + discovery + team + living-claims + go-nogo + p2p + vibe-proof + pstack)"

[[ -x "$SKILL_DIR/scripts/generate-docs-dashboard.sh" ]] || [[ -f "$SKILL_DIR/scripts/generate-docs-dashboard.sh" ]] \
  || fail "Missing skill-tree scripts/generate-docs-dashboard.sh"
ok "generate-docs-dashboard.sh present"

PT="$SKILL_DIR/references/plan-template.md"
grep -F -q "Implementation bridge" "$PT" || fail "plan-template missing Implementation bridge section"
ok "plan-template has Implementation bridge"

ST="$SKILL_DIR/references/status-taxonomy.md"
for label in Real Dual Local Demo Partial Planned Unknown Index; do
  grep -F -q "\`$label\`" "$ST" || fail "status-taxonomy missing label: $label"
done
ok "status-taxonomy labels present"

RUNTIME="$SKILL_DIR/scripts"
[[ -f "$RUNTIME/survey-docs.sh" ]] || fail "missing skill-tree scripts/survey-docs.sh"
chmod +x "$RUNTIME/survey-docs.sh" 2>/dev/null || true
if grep -E -q '\b(curl|wget|nc)\b|https?://' "$RUNTIME/survey-docs.sh"; then
  fail "survey-docs.sh must not use network tools or URLs"
fi
ok "survey-docs.sh present (air-gapped, ships with the skill tree)"

[[ -f "$RUNTIME/audit-claims.sh" ]] || fail "missing skill-tree scripts/audit-claims.sh"
chmod +x "$RUNTIME/audit-claims.sh" 2>/dev/null || true
if grep -E -q '\b(curl|wget|nc)\b|https?://' "$RUNTIME/audit-claims.sh"; then
  fail "audit-claims.sh must not use network tools or URLs"
fi
grep -F -q -- "--list-changed" "$RUNTIME/audit-claims.sh" \
  || fail "audit-claims.sh missing --list-changed helper"
grep -F -q -- "--list-claims" "$RUNTIME/audit-claims.sh" \
  || fail "audit-claims.sh missing --list-claims helper"
grep -F -q -- "--upsert-claims" "$RUNTIME/audit-claims.sh" \
  || fail "audit-claims.sh missing --upsert-claims helper"
grep -F -q -- "--record-haken" "$RUNTIME/audit-claims.sh" \
  || fail "audit-claims.sh missing --record-haken helper"
grep -F -q -- "--cascade-recommend" "$RUNTIME/audit-claims.sh" \
  || fail "audit-claims.sh missing --cascade-recommend helper"
grep -F -q -- "--group-by provenance" "$RUNTIME/audit-claims.sh" \
  || fail "audit-claims.sh missing --group-by provenance helper"
[[ -f "$ROOT/.github/workflows/docs-audit.yml" ]] || fail "missing .github/workflows/docs-audit.yml"
grep -F -q "audit-claims.sh" "$ROOT/.github/workflows/docs-audit.yml" \
  || fail "docs-audit.yml must invoke audit-claims.sh"
if grep -E -q 'run:.*--(list-changed|list-claims|upsert-claims|record-haken|cascade-recommend|group-by)' "$ROOT/.github/workflows/docs-audit.yml"; then
  fail "docs-audit.yml must not invoke change-set helpers (CI gate is whole-matrix)"
fi
ok "audit-claims.sh present (air-gapped, ships with skill tree) + example docs-audit whole-matrix gate"

[[ -x "$RUNTIME/ci-surface.sh" ]] || fail "missing skill-tree scripts/ci-surface.sh"
grep -F -q "scripts/audit-claims.sh" "$ROOT/install.sh" \
  || fail "install.sh must reference the skill-tree runtime scripts"
[[ -f "$SKILL_DIR/references/vercel-ci.md" ]] || fail "missing references/vercel-ci.md"
grep -F -q "ci-surface.sh" "$SKILL_DIR/references/vercel-ci.md" \
  || fail "vercel-ci.md must name ci-surface.sh"
grep -F -q "docs-audit.yml" "$SKILL_DIR/references/vercel-ci.md" \
  || fail "vercel-ci.md must keep the Actions example"
if grep -E -q '\b(curl|wget|nc)\b|https?://' "$RUNTIME/audit-claims.sh"; then
  fail "audit-claims.sh must stay air-gapped after the Vercel surface"
fi
ok "ci-surface.sh ships with the skill tree; Actions example kept; audit-claims.sh still air-gapped"

grep -F -q "Surface coverage" "$SKILL_DIR/references/agents-md-template.md" || \
  fail "agents-md-template missing Surface coverage"
grep -F -q "code wins" "$SKILL_DIR/references/agents-md-template.md" || \
  fail "agents-md-template missing code wins"
grep -F -q "docs/plans" "$SKILL_DIR/references/agents-md-template.md" || \
  fail "agents-md-template missing docs/plans"
grep -F -q "Package index" "$SKILL_DIR/references/agents-md-template.md" || \
  fail "agents-md-template missing Package index"
grep -F -q "docs/team/OWNERS.md" "$SKILL_DIR/references/agents-md-template.md" || \
  fail "agents-md-template missing Team docs/team/OWNERS.md link"
grep -F -q "docs/ops/go-nogo.md" "$SKILL_DIR/references/agents-md-template.md" || \
  fail "agents-md-template missing Go/no-go docs/ops/go-nogo.md link"
ok "agents-md-template has Plans + Surface coverage + Package index + Team + Go/no-go + code wins"

grep -F -q "Owner" "$SKILL_DIR/references/team-owners-template.md" || \
  fail "team-owners-template missing Owner"
grep -F -q "Approved by" "$SKILL_DIR/references/team-approval-notes-template.md" || \
  fail "team-approval-notes-template missing Approved by"
grep -F -q "last approved" "$SKILL_DIR/references/team-approval-notes-template.md" || \
  grep -F -q "Last approved" "$SKILL_DIR/references/team-approval-notes-template.md" || \
  fail "team-approval-notes-template missing last approved"
ok "team owner + approval-notes templates present"

# Template telemetry was withdrawn from the skill surface (does not serve north star).
[[ ! -f "$SKILL_DIR/references/template-telemetry.md" ]] \
  || fail "template-telemetry.md must stay withdrawn (no skill-tree procedure)"
[[ ! -f "$ROOT/scripts/template-telemetry.sh" ]] \
  || fail "template-telemetry.sh must stay withdrawn (no shipped ledger ritual)"
ok "template telemetry withdrawn from skill tree + scripts"

grep -F -q "Canonical authority" "$SKILL_DIR/references/feature-readme-template.md" || \
  fail "feature-readme-template missing Canonical authority"
grep -F -q "Cold-agent readable" "$SKILL_DIR/references/feature-readme-template.md" || \
  fail "feature-readme-template missing Cold-agent readable"
grep -F -q "Next actions" "$SKILL_DIR/references/feature-readme-template.md" || \
  fail "feature-readme-template missing Next actions"
ok "feature-readme-template has Canonical authority + Cold-agent readable"

grep -Eq '^[a-z0-9]+(-[a-z0-9]+)*$' <<< "$NAME_VAL" || fail "name violates agentskills.io pattern"

# Independent truth checks + behavioral suite run in parallel. All are
# air-gapped and read-only on tracked files, so wall time is the slowest
# stage instead of the sum (shellcheck is the long pole).
TMPD="$(mktemp -d)"
trap 'rm -rf "$TMPD"' EXIT
BG_NAMES=()
BG_PIDS=()
bg() {
  local name="$1"; shift
  ( "$@" ) >"$TMPD/$name.log" 2>&1 &
  BG_NAMES+=("$name")
  BG_PIDS+=("$!")
}
bg_pid() {
  local want="$1" i
  for i in "${!BG_NAMES[@]}"; do
    if [[ "${BG_NAMES[$i]}" == "$want" ]]; then
      printf '%s' "${BG_PIDS[$i]}"
      return 0
    fi
  done
  return 1
}
has_bg() { bg_pid "$1" >/dev/null 2>&1; }
finish() {
  local name="$1" msg="$2" rc=0 pid
  pid="$(bg_pid "$name")"
  wait "$pid" || rc=$?
  if [[ -s "$TMPD/$name.log" ]]; then
    cat "$TMPD/$name.log"
  fi
  [[ "$rc" -eq 0 ]] || fail "$msg"
}

if command -v shellcheck >/dev/null 2>&1; then
  bg shellcheck shellcheck -S warning \
    "$ROOT/install.sh" \
    "$ROOT"/scripts/*.sh \
    "$SKILL_DIR"/scripts/*.sh \
    "$SKILL_DIR"/scripts/lib/*.sh
else
  echo "… shellcheck not installed locally (release-gate runs it)"
fi

HARDEN="$ROOT/scripts/test-skill-hardening.sh"
if [[ -f "$HARDEN" ]]; then
  bg hardening bash "$HARDEN"
else
  fail "missing scripts/test-skill-hardening.sh"
fi

bg contract bash "$ROOT/scripts/check-contract.sh"
bg links bash "$ROOT/scripts/check-doc-links.sh"
bg anchors python3 "$ROOT/scripts/check-doc-anchors.py"
if [[ -f "$ROOT/docs/audit/claims-matrix.md" ]]; then
  bg claims bash "$RUNTIME/audit-claims.sh" "$ROOT"
fi
if [[ -f "$ROOT/tests/test_site.py" ]]; then
  bg site python3 -m unittest tests.test_site
fi
if [[ -f "$ROOT/scripts/bench-gate.py" && -f "$ROOT/docs/audit/perf-baseline.json" \
  && -f "$ROOT/docs/audit/perf-after.json" && -f "$ROOT/docs/audit/perf-report.md" ]]; then
  bg perf python3 "$ROOT/scripts/bench-gate.py" --check \
    "$ROOT/docs/audit/perf-baseline.json" \
    "$ROOT/docs/audit/perf-after.json" \
    "$ROOT/docs/audit/perf-report.md"
fi

finish contract "contract manifest failed"
finish links "doc link check failed"
finish anchors "doc anchor check failed"
if has_bg claims; then
  finish claims "claims matrix gate failed"
  ok "claims matrix gate passes (critical Contradicted = 0)"
fi
if has_bg site; then
  finish site "site tests failed"
  ok "site tests pass (version, links, ids, facts)"
fi
if has_bg perf; then
  finish perf "perf evidence check failed"
  ok "perf evidence matches saved report"
fi
if has_bg shellcheck; then
  finish shellcheck "shellcheck failed"
  ok "shellcheck clean (warning level)"
fi

echo ""
finish hardening "test-skill-hardening.sh failed"

echo ""
echo "✅ Validation passed for $SKILL_DIR"
