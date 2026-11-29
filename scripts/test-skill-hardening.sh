#!/usr/bin/env bash
# test-skill-hardening.sh — fixtures, golden mode anchors, version sync, dashboard smoke
set -euo pipefail

ROOT="$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SKILL_DIR="$ROOT/skills/documentation-manager"
SKILL_FILE="$SKILL_DIR/SKILL.md"
MODES="$SKILL_DIR/references/modes.md"
FIX="$ROOT/scripts/fixtures"
FAILS=0

fail() { echo "FAIL: $*" >&2; FAILS=$((FAILS + 1)); }
ok()   { echo "✓ $*"; }

echo "→ Skill hardening tests ($ROOT)"

# ─── Version single source of truth ──────────────────────────────────────────
FM=$(awk 'BEGIN{n=0} /^---$/{n++; next} n==1{print} n==2{exit}' "$SKILL_FILE")
VER=$(echo "$FM" | awk -F'"' '/version:/{print $2; exit}')
[[ -n "$VER" ]] || VER=$(echo "$FM" | awk -F"'" '/version:/{print $2; exit}')
[[ -n "$VER" ]] || fail "no version in SKILL.md frontmatter"
ok "SKILL version: $VER"

grep -q "v${VER}" "$ROOT/README.md" || fail "README.md missing v${VER}"
grep -q "skill-${VER}" "$ROOT/README.md" || grep -q "skill-$VER" "$ROOT/README.md" \
  || fail "README.md badge missing skill-${VER}"
grep -q "skill version \*\*${VER}\*\*" "$ROOT/AGENTS.md" \
  || grep -q "**${VER}**" "$ROOT/AGENTS.md" \
  || fail "AGENTS.md missing skill version ${VER}"
ok "version sync README + AGENTS ↔ SKILL ($VER)"

# ─── Fixtures present ───────────────────────────────────────────────────────
for f in thin-repo mature-repo no-docs-repo python-thin-repo go-thin-repo go-workspace-repo cargo-primary-repo monorepo-thin \
  gradle-multimodule maven-multimodule \
  golden/autopilot-cases.tsv claims-pass claims-fail claims-none claims-breadcrumbs survey-heuristics; do
  [[ -e "$FIX/$f" ]] || fail "missing fixture $f"
done
ok "fixtures present (thin, mature, no-docs, python-thin, go-thin, go-workspace, cargo-primary, monorepo-thin, gradle-multimodule, maven-multimodule, golden, claims-*, survey-heuristics)"

# thin: code, no hub/docs
[[ -f "$FIX/thin-repo/src/app/index.ts" ]] || fail "thin-repo missing code"
[[ ! -f "$FIX/thin-repo/AGENTS.md" ]] || fail "thin-repo should not have AGENTS.md"
[[ ! -d "$FIX/thin-repo/docs" ]] || fail "thin-repo should not have docs/"
ok "thin-repo shape"

# mature: hub + feature + plan + code
[[ -f "$FIX/mature-repo/AGENTS.md" ]] || fail "mature missing AGENTS.md"
[[ -f "$FIX/mature-repo/docs/features/billing/README.md" ]] || fail "mature missing feature pack"
[[ -f "$FIX/mature-repo/docs/plans/invite/README.md" ]] || fail "mature missing plan"
[[ -f "$FIX/mature-repo/src/billing/index.ts" ]] || fail "mature missing billing code"
ok "mature-repo shape"

# no-docs: only readme-ish
[[ -f "$FIX/no-docs-repo/README.md" ]] || fail "no-docs missing README"
[[ ! -d "$FIX/no-docs-repo/docs" ]] || fail "no-docs should not have docs/"
ok "no-docs-repo shape"

# python-thin: polyglot non-TS fixture (no hub/docs, no invented APIs)
[[ -f "$FIX/python-thin-repo/pyproject.toml" ]] || fail "python-thin missing pyproject.toml"
[[ -f "$FIX/python-thin-repo/src/hello_app/__init__.py" ]] || fail "python-thin missing package source"
[[ ! -f "$FIX/python-thin-repo/AGENTS.md" ]] || fail "python-thin should not have AGENTS.md"
[[ ! -d "$FIX/python-thin-repo/docs" ]] || fail "python-thin should not have docs/"
[[ ! -f "$FIX/python-thin-repo/package.json" ]] || fail "python-thin should not be node"
ok "python-thin-repo shape"

# go-thin: polyglot non-TS fixture
[[ -f "$FIX/go-thin-repo/go.mod" ]] || fail "go-thin missing go.mod"
[[ -f "$FIX/go-thin-repo/cmd/hello/main.go" ]] || fail "go-thin missing cmd entry"
[[ -f "$FIX/go-thin-repo/internal/greet/greet.go" ]] || fail "go-thin missing internal package"
[[ ! -f "$FIX/go-thin-repo/AGENTS.md" ]] || fail "go-thin should not have AGENTS.md"
[[ ! -d "$FIX/go-thin-repo/docs" ]] || fail "go-thin should not have docs/"
ok "go-thin-repo shape"

# ─── detect-stack.sh drives real fixtures (shipped entry point) ─────────────
DETECT="$ROOT/skills/documentation-manager/scripts/detect-stack.sh"
[[ -f "$DETECT" ]] || fail "missing scripts/detect-stack.sh"
chmod +x "$DETECT" 2>/dev/null || true
node_out=$(bash "$DETECT" "$FIX/thin-repo")
echo "$node_out" | grep -qw "node-ts" || fail "detect-stack thin-repo expected node-ts, got: $node_out"
py_out=$(bash "$DETECT" "$FIX/python-thin-repo")
echo "$py_out" | grep -qw "python" || fail "detect-stack python-thin expected python, got: $py_out"
echo "$py_out" | grep -qw "node-ts" && fail "detect-stack python-thin must not report node-ts: $py_out"
go_out=$(bash "$DETECT" "$FIX/go-thin-repo")
echo "$go_out" | grep -qw "go" || fail "detect-stack go-thin expected go, got: $go_out"
echo "$go_out" | grep -qw "node-ts" && fail "detect-stack go-thin must not report node-ts: $go_out"
# go.work workspace root without root go.mod must still emit go (#51)
[[ -f "$FIX/go-workspace-repo/go.work" ]] || fail "go-workspace missing go.work"
[[ -f "$FIX/go-workspace-repo/apps/api/go.mod" ]] || fail "go-workspace missing apps/api/go.mod"
[[ -f "$FIX/go-workspace-repo/apps/cli/go.mod" ]] || fail "go-workspace missing apps/cli/go.mod"
[[ ! -f "$FIX/go-workspace-repo/go.mod" ]] || fail "go-workspace must not have root go.mod"
[[ ! -f "$FIX/go-workspace-repo/AGENTS.md" ]] || fail "go-workspace should not have AGENTS.md"
[[ ! -d "$FIX/go-workspace-repo/docs" ]] || fail "go-workspace should not have docs/"
gw_stack=$(bash "$DETECT" "$FIX/go-workspace-repo")
echo "$gw_stack" | grep -qx "go" || fail "detect-stack go-workspace expected go, got: $gw_stack"
echo "$gw_stack" | grep -qw "node-ts" && fail "detect-stack go-workspace must not report node-ts: $gw_stack"
# Negative: orphan go.sum or cmd+internal without go.mod must not claim go
_edge=$(mktemp -d)
touch "$_edge/go.sum"
edge_out=$(bash "$DETECT" "$_edge")
echo "$edge_out" | grep -qw "go" && fail "detect-stack orphan go.sum must not report go, got: $edge_out"
rm -rf "$_edge"
_edge=$(mktemp -d)
mkdir -p "$_edge/cmd" "$_edge/internal"
edge_out=$(bash "$DETECT" "$_edge")
echo "$edge_out" | grep -qw "go" && fail "detect-stack cmd+internal without go.mod must not report go, got: $edge_out"
rm -rf "$_edge"
# Cargo-primary + secondary package.json must not emit node-ts (rust is not MVP)
[[ -f "$FIX/cargo-primary-repo/Cargo.toml" ]] || fail "cargo-primary missing Cargo.toml"
[[ -f "$FIX/cargo-primary-repo/rust-toolchain" ]] || fail "cargo-primary missing rust-toolchain"
[[ -f "$FIX/cargo-primary-repo/package.json" ]] || fail "cargo-primary missing secondary package.json"
[[ ! -f "$FIX/cargo-primary-repo/AGENTS.md" ]] || fail "cargo-primary should not have AGENTS.md"
[[ ! -d "$FIX/cargo-primary-repo/docs" ]] || fail "cargo-primary should not have docs/"
_cargo_err=$(mktemp)
cargo_out=$(bash "$DETECT" "$FIX/cargo-primary-repo" 2>"$_cargo_err")
echo "$cargo_out" | grep -qx "unknown" || fail "detect-stack cargo-primary expected unknown, got: $cargo_out"
echo "$cargo_out" | grep -qw "node-ts" && fail "detect-stack cargo-primary must not report node-ts: $cargo_out"
grep -q "gap: rust present" "$_cargo_err" || fail "detect-stack cargo-primary expected rust gap on stderr, got: $(cat "$_cargo_err")"
rm -f "$_cargo_err"
# Strong Node workspace + Cargo = keep node-ts (mixed-with-gap), still no rust token
_mix=$(mktemp -d)
printf '[workspace]\nmembers = ["crates/x"]\n' > "$_mix/Cargo.toml"
mkdir -p "$_mix/crates/x"
printf '[package]\nname = "x"\nversion = "0.1.0"\n' > "$_mix/crates/x/Cargo.toml"
printf '%s\n' '{"name":"root","private":true,"workspaces":["packages/*"]}' > "$_mix/package.json"
mkdir -p "$_mix/packages/web"
printf '%s\n' '{"name":"web"}' > "$_mix/packages/web/package.json"
_mix_err=$(mktemp)
mix_out=$(bash "$DETECT" "$_mix" 2>"$_mix_err")
echo "$mix_out" | grep -qw "node-ts" || fail "detect-stack cargo+workspaces expected node-ts, got: $mix_out"
echo "$mix_out" | grep -qw "unknown" && fail "detect-stack cargo+workspaces must not print unknown with node-ts: $mix_out"
grep -q "gap: rust present" "$_mix_err" || fail "detect-stack cargo+workspaces expected rust gap on stderr"
rm -rf "$_mix" "$_mix_err"
# Nested Node only (no root manifest, #56)
[[ -f "$FIX/nested-node-tools/tools/doc-helper/package.json" ]] || fail "nested-node-tools missing tools/doc-helper/package.json"
[[ ! -f "$FIX/nested-node-tools/package.json" ]] || fail "nested-node-tools must not have root package.json"
nest_stack=$(bash "$DETECT" "$FIX/nested-node-tools")
echo "$nest_stack" | grep -qx "node-ts" || fail "detect-stack nested-node-tools expected node-ts, got: $nest_stack"
ok "detect-stack.sh on node + python + go fixtures (+ go.work workspace + negative go edges + cargo-primary + nested-node-tools)"

# monorepo-thin: multi-package workspace signals, no root hub/docs
[[ -f "$FIX/monorepo-thin/pnpm-workspace.yaml" ]] || fail "monorepo-thin missing pnpm-workspace.yaml"
[[ -f "$FIX/monorepo-thin/package.json" ]] || fail "monorepo-thin missing package.json"
[[ -f "$FIX/monorepo-thin/packages/api/package.json" ]] || fail "monorepo-thin missing packages/api"
[[ -f "$FIX/monorepo-thin/packages/web/package.json" ]] || fail "monorepo-thin missing packages/web"
[[ -f "$FIX/monorepo-thin/packages/api/src/index.ts" ]] || fail "monorepo-thin missing api code"
[[ -f "$FIX/monorepo-thin/packages/web/src/index.ts" ]] || fail "monorepo-thin missing web code"
[[ ! -f "$FIX/monorepo-thin/AGENTS.md" ]] || fail "monorepo-thin should not have root AGENTS.md"
[[ ! -d "$FIX/monorepo-thin/docs" ]] || fail "monorepo-thin should not have root docs/"
ok "monorepo-thin shape"

# ─── detect-packages.sh drives monorepo fixture (shipped entry point) ───────
DPKG="$ROOT/skills/documentation-manager/scripts/detect-packages.sh"
[[ -f "$DPKG" ]] || fail "missing skill-tree scripts/detect-packages.sh"
chmod +x "$DPKG" 2>/dev/null || true
pkg_out=$(bash "$DPKG" "$FIX/monorepo-thin")
echo "$pkg_out" | grep -qx "packages/api" || fail "detect-packages expected packages/api, got: $pkg_out"
echo "$pkg_out" | grep -qx "packages/web" || fail "detect-packages expected packages/web, got: $pkg_out"
pkg_count=$(echo "$pkg_out" | grep -c . || true)
[[ "$pkg_count" -ge 2 ]] || fail "detect-packages monorepo-thin expected ≥2 packages, got $pkg_count"
# single-repo fixtures must not invent packages
single_out=$(bash "$DPKG" "$FIX/thin-repo")
[[ -z "${single_out// }" ]] || fail "detect-packages thin-repo should be empty, got: $single_out"
# go.work multi-module (temp) — shipped path must resolve use ( ./mod ) blocks
_gw=$(mktemp -d)
mkdir -p "$_gw/mod-a" "$_gw/mod-b"
printf 'module a\n' > "$_gw/mod-a/go.mod"
printf 'module b\n' > "$_gw/mod-b/go.mod"
cat > "$_gw/go.work" <<'EOF'
go 1.22
use (
	./mod-a
	./mod-b
)
EOF
gw_out=$(bash "$DPKG" "$_gw")
echo "$gw_out" | grep -qx "mod-a" || fail "detect-packages go.work expected mod-a, got: $gw_out"
echo "$gw_out" | grep -qx "mod-b" || fail "detect-packages go.work expected mod-b, got: $gw_out"
rm -rf "$_gw"
# Persistent go.work fixture: packages and stack must agree (#51)
pkg_gw=$(bash "$DPKG" "$FIX/go-workspace-repo")
echo "$pkg_gw" | grep -qx "apps/api" || fail "detect-packages go-workspace expected apps/api, got: $pkg_gw"
echo "$pkg_gw" | grep -qx "apps/cli" || fail "detect-packages go-workspace expected apps/cli, got: $pkg_gw"
# npm workspaces only (no pnpm-workspace.yaml)
_nw=$(mktemp -d)
mkdir -p "$_nw/packages/a" "$_nw/packages/b"
printf '%s\n' '{"name":"root","private":true,"workspaces":["packages/*"]}' > "$_nw/package.json"
printf '%s\n' '{"name":"a"}' > "$_nw/packages/a/package.json"
printf '%s\n' '{"name":"b"}' > "$_nw/packages/b/package.json"
nw_out=$(bash "$DPKG" "$_nw")
echo "$nw_out" | grep -qx "packages/a" || fail "detect-packages npm workspaces expected packages/a, got: $nw_out"
echo "$nw_out" | grep -qx "packages/b" || fail "detect-packages npm workspaces expected packages/b, got: $nw_out"
rm -rf "$_nw"
# Cargo workspace members (not silent empty)
pkg_cargo=$(bash "$DPKG" "$FIX/cargo-primary-repo" 2>/dev/null)
echo "$pkg_cargo" | grep -qx "crates/core" || fail "detect-packages cargo-primary expected crates/core, got: $pkg_cargo"
echo "$pkg_cargo" | grep -qx "crates/cli" || fail "detect-packages cargo-primary expected crates/cli, got: $pkg_cargo"
# members = ["crates/*"] glob
_cglob=$(mktemp -d)
mkdir -p "$_cglob/crates/a" "$_cglob/crates/b"
printf '[workspace]\nmembers = ["crates/*"]\n' > "$_cglob/Cargo.toml"
printf '[package]\nname = "a"\nversion = "0.1.0"\n' > "$_cglob/crates/a/Cargo.toml"
printf '[package]\nname = "b"\nversion = "0.1.0"\n' > "$_cglob/crates/b/Cargo.toml"
cglob_out=$(bash "$DPKG" "$_cglob" 2>/dev/null)
echo "$cglob_out" | grep -qx "crates/a" || fail "detect-packages Cargo glob expected crates/a, got: $cglob_out"
echo "$cglob_out" | grep -qx "crates/b" || fail "detect-packages Cargo glob expected crates/b, got: $cglob_out"
rm -rf "$_cglob"
# Cargo workspace present but members unresolved → empty + stderr gap
_cg=$(mktemp -d)
printf '[workspace]\nresolver = "2"\n' > "$_cg/Cargo.toml"
_cg_err=$(mktemp)
cg_out=$(bash "$DPKG" "$_cg" 2>"$_cg_err")
[[ -z "${cg_out// }" ]] || fail "detect-packages unresolved Cargo workspace should be empty, got: $cg_out"
grep -q "gap: Cargo workspace present" "$_cg_err" || fail "detect-packages unresolved Cargo workspace expected gap on stderr, got: $(cat "$_cg_err")"
rm -rf "$_cg" "$_cg_err"
nest_pkg=$(bash "$DPKG" "$FIX/nested-node-tools")
echo "$nest_pkg" | grep -qx "tools/doc-helper" || fail "detect-packages nested-node-tools expected tools/doc-helper, got: $nest_pkg"
ok "detect-packages.sh on monorepo-thin (+ empty thin + go.work + npm workspaces + cargo members + nested-node-tools)"

# JVM roots (Gradle / Maven): stdout stays unknown (no jvm token), stderr names the
# build tool, the nested probe does not run, and declared modules that exist are listed.
[[ -f "$FIX/gradle-multimodule/settings.gradle" ]] || fail "gradle-multimodule missing settings.gradle"
[[ -f "$FIX/gradle-multimodule/build.gradle" ]] || fail "gradle-multimodule missing build.gradle"
[[ -f "$FIX/gradle-multimodule/app/build.gradle" ]] || fail "gradle-multimodule missing app"
[[ -f "$FIX/gradle-multimodule/feature/api/build.gradle" ]] || fail "gradle-multimodule missing feature/api"
[[ -f "$FIX/gradle-multimodule/lib/build.gradle" ]] || fail "gradle-multimodule missing lib"
[[ -d "$FIX/gradle-multimodule/commented" ]] || fail "gradle-multimodule missing commented dir"
[[ ! -e "$FIX/gradle-multimodule/not" ]] || fail "gradle-multimodule must not have not/there on disk"
[[ ! -f "$FIX/gradle-multimodule/AGENTS.md" ]] || fail "gradle-multimodule should not have AGENTS.md"
[[ ! -d "$FIX/gradle-multimodule/docs" ]] || fail "gradle-multimodule should not have docs/"
_gerr=$(mktemp)
g_out=$(bash "$DETECT" "$FIX/gradle-multimodule" 2>"$_gerr")
[[ "$g_out" == "unknown" ]] || fail "detect-stack gradle expected unknown, got: $g_out"
echo "$g_out" | grep -qw "jvm" && fail "detect-stack gradle must not emit a jvm token: $g_out"
[[ "$(cat "$_gerr")" == "detect-stack: gap: gradle present; not an MVP token" ]] \
  || fail "detect-stack gradle stderr, got: $(cat "$_gerr")"
rm -f "$_gerr"
g_pkg=$(bash "$DPKG" "$FIX/gradle-multimodule")
[[ "$g_pkg" == $'app\nfeature/api\nlib' ]] \
  || fail "detect-packages gradle expected app, feature/api, lib, got: $g_pkg"

[[ -f "$FIX/maven-multimodule/pom.xml" ]] || fail "maven-multimodule missing pom.xml"
[[ -f "$FIX/maven-multimodule/app/pom.xml" ]] || fail "maven-multimodule missing app"
[[ -f "$FIX/maven-multimodule/libs/core/pom.xml" ]] || fail "maven-multimodule missing libs/core"
[[ -d "$FIX/maven-multimodule/commented-out" ]] || fail "maven-multimodule missing commented-out dir"
[[ ! -e "$FIX/maven-multimodule/missing-mod" ]] || fail "maven-multimodule must not have missing-mod on disk"
[[ ! -f "$FIX/maven-multimodule/AGENTS.md" ]] || fail "maven-multimodule should not have AGENTS.md"
[[ ! -d "$FIX/maven-multimodule/docs" ]] || fail "maven-multimodule should not have docs/"
_merr=$(mktemp)
m_out=$(bash "$DETECT" "$FIX/maven-multimodule" 2>"$_merr")
[[ "$m_out" == "unknown" ]] || fail "detect-stack maven expected unknown, got: $m_out"
echo "$m_out" | grep -qw "jvm" && fail "detect-stack maven must not emit a jvm token: $m_out"
[[ "$(cat "$_merr")" == "detect-stack: gap: maven present; not an MVP token" ]] \
  || fail "detect-stack maven stderr, got: $(cat "$_merr")"
rm -f "$_merr"
m_pkg=$(bash "$DPKG" "$FIX/maven-multimodule")
[[ "$m_pkg" == $'app\nlibs/core' ]] \
  || fail "detect-packages maven expected app, libs/core, got: $m_pkg"

# Skipped probe: a depth-2 package.json must not change the token while the JVM root
# files are present. Removing those root files is the control — the same decoy is node-ts.
_jvm=$(mktemp -d)
cp -R "$FIX/gradle-multimodule/." "$_jvm/"
mkdir -p "$_jvm/tools/decoy"
printf '%s\n' '{"name":"decoy"}' > "$_jvm/tools/decoy/package.json"
_jerr=$(mktemp)
j_out=$(bash "$DETECT" "$_jvm" 2>"$_jerr")
[[ "$j_out" == "unknown" ]] || fail "gradle root must skip nested probe, got: $j_out"
echo "$j_out" | grep -qw "node-ts" && fail "gradle nested probe ran (node-ts from tools/decoy)"
grep -q "gap: gradle present; not an MVP token" "$_jerr" \
  || fail "gradle decoy tree missing gap note: $(cat "$_jerr")"
j_pkg=$(bash "$DPKG" "$_jvm")
[[ "$j_pkg" == $'app\nfeature/api\nlib' ]] \
  || fail "gradle decoy tree must not list tools/decoy, got: $j_pkg"
rm -f "$_jvm/build.gradle" "$_jvm/settings.gradle" "$_jvm/build.gradle.kts" "$_jvm/settings.gradle.kts" "$_jvm/pom.xml"
c_out=$(bash "$DETECT" "$_jvm" 2>"$_jerr")
[[ "$c_out" == "node-ts" ]] \
  || fail "without a gradle root the nested probe should see tools/decoy, got: $c_out"
grep -q "gap: gradle present" "$_jerr" \
  && fail "control without gradle root must not emit a gradle gap: $(cat "$_jerr")"
c_pkg=$(bash "$DPKG" "$_jvm")
[[ "$c_pkg" == "tools/decoy" ]] || fail "control packages expected tools/decoy, got: $c_pkg"
rm -rf "$_jvm"
rm -f "$_jerr"

_mv=$(mktemp -d)
cp -R "$FIX/maven-multimodule/." "$_mv/"
mkdir -p "$_mv/tools/decoy"
printf '%s\n' '{"name":"decoy"}' > "$_mv/tools/decoy/package.json"
_mverr=$(mktemp)
mv_out=$(bash "$DETECT" "$_mv" 2>"$_mverr")
[[ "$mv_out" == "unknown" ]] || fail "maven root must skip nested probe, got: $mv_out"
echo "$mv_out" | grep -qw "node-ts" && fail "maven nested probe ran (node-ts from tools/decoy)"
mv_pkg=$(bash "$DPKG" "$_mv")
[[ "$mv_pkg" == $'app\nlibs/core' ]] \
  || fail "maven decoy tree must not list tools/decoy, got: $mv_pkg"
rm -f "$_mv/pom.xml"
mv_ctrl=$(bash "$DETECT" "$_mv" 2>"$_mverr")
[[ "$mv_ctrl" == "node-ts" ]] \
  || fail "without pom.xml the nested probe should see tools/decoy, got: $mv_ctrl"
rm -rf "$_mv"
rm -f "$_mverr"

# build.gradle.kts alone: gap + skip, even when the probe would otherwise be the only hit
_bg=$(mktemp -d)
mkdir -p "$_bg/tools/decoy"
printf '%s\n' '{"name":"decoy"}' > "$_bg/tools/decoy/package.json"
printf '\n' > "$_bg/build.gradle.kts"
_berr=$(mktemp)
bg_out=$(bash "$DETECT" "$_bg" 2>"$_berr")
[[ "$bg_out" == "unknown" ]] || fail "build.gradle.kts expected unknown, got: $bg_out"
echo "$bg_out" | grep -qw "node-ts" && fail "build.gradle.kts must skip nested probe"
[[ "$(cat "$_berr")" == "detect-stack: gap: gradle present; not an MVP token" ]] \
  || fail "build.gradle.kts stderr, got: $(cat "$_berr")"
bg_pkg=$(bash "$DPKG" "$_bg")
[[ -z "$bg_pkg" ]] || fail "build.gradle.kts with no modules should list nothing, got: $bg_pkg"
rm -rf "$_bg"
rm -f "$_berr"

# settings.gradle.kts: paren form, :b:c, multi-line include(; not includeBuild or // comments
_kts=$(mktemp -d)
mkdir -p "$_kts/a" "$_kts/b/c" "$_kts/nested/mod" "$_kts/nope"
cat > "$_kts/settings.gradle.kts" <<'EOF'
include("a")
include(":b:c")
include(
    "nested:mod"
)
// include("nope")
includeBuild("build-logic")
EOF
_kerr=$(mktemp)
k_out=$(bash "$DETECT" "$_kts" 2>"$_kerr")
[[ "$k_out" == "unknown" ]] || fail "settings.gradle.kts expected unknown, got: $k_out"
[[ "$(cat "$_kerr")" == "detect-stack: gap: gradle present; not an MVP token" ]] \
  || fail "settings.gradle.kts stderr, got: $(cat "$_kerr")"
k_pkg=$(bash "$DPKG" "$_kts")
[[ "$k_pkg" == $'a\nb/c\nnested/mod' ]] \
  || fail "detect-packages kts expected a, b/c, nested/mod, got: $k_pkg"
rm -rf "$_kts"
rm -f "$_kerr"

# Both build tools: one note each, still no jvm token. A root package.json stays node-ts.
_both=$(mktemp -d)
printf '\n' > "$_both/build.gradle"
printf '%s\n' '<project></project>' > "$_both/pom.xml"
_both_err=$(mktemp)
both_out=$(bash "$DETECT" "$_both" 2>"$_both_err")
[[ "$both_out" == "unknown" ]] || fail "gradle+maven expected unknown, got: $both_out"
[[ "$(cat "$_both_err")" == $'detect-stack: gap: gradle present; not an MVP token\ndetect-stack: gap: maven present; not an MVP token' ]] \
  || fail "gradle+maven stderr, got: $(cat "$_both_err")"
rm -rf "$_both"
rm -f "$_both_err"
_mix=$(mktemp -d)
printf '%s\n' '{"name":"tooling"}' > "$_mix/package.json"
printf '\n' > "$_mix/build.gradle"
_mix_err=$(mktemp)
mix_jvm=$(bash "$DETECT" "$_mix" 2>"$_mix_err")
[[ "$mix_jvm" == "node-ts" ]] || fail "root package.json + build.gradle expected node-ts, got: $mix_jvm"
echo "$mix_jvm" | grep -qw "unknown" && fail "root package.json + build.gradle must not print unknown: $mix_jvm"
grep -q "gap: gradle present; not an MVP token" "$_mix_err" \
  || fail "root package.json + build.gradle missing gradle gap: $(cat "$_mix_err")"
rm -rf "$_mix"
rm -f "$_mix_err"
ok "detect-stack + detect-packages JVM roots (gradle + maven gap, skipped probe, module list)"

# ─── survey-docs.sh cold-start heuristics (issue #11) ────────────────────────
SURVEY="$ROOT/skills/documentation-manager/scripts/survey-docs.sh"
SURVFIX="$FIX/survey-heuristics"
[[ -f "$SURVEY" ]] || fail "missing scripts/survey-docs.sh"
chmod +x "$SURVEY" 2>/dev/null || true
if grep -E -q '\b(curl|wget|nc)\b|https?://' "$SURVEY"; then
  fail "survey-docs.sh must not use network tools or URLs"
fi
[[ -f "$SURVFIX/Readme.md" ]] || fail "survey-heuristics missing CapCase Readme.md"
# Case-insensitive filesystems (macOS APFS) map README.md and Readme.md to the
# same file, so a plain [[ -f README.md ]] check can never distinguish duplicates.
# Count case-insensitive readme names instead: >1 means a real duplicate pair
# (only possible on case-sensitive FS); <=1 preserves the fixture's intent.
[[ "$(ls -1 "$SURVFIX" | grep -ic '^readme\.md$')" -le 1 ]] || fail "survey-heuristics must not also have a duplicate-case README.md"
[[ -f "$SURVFIX/src/TableHeadRenderer.tsx" ]] || fail "survey-heuristics missing TableHeadRenderer.tsx"
[[ -f "$SURVFIX/examples/Button.md" ]] || fail "survey-heuristics missing examples/Button.md"
readme_out=$(bash "$SURVEY" --readme "$SURVFIX")
echo "$readme_out" | grep -qx "Readme.md" \
  || fail "survey-docs --readme must find CapCase Readme.md, got: $readme_out"
echo "$readme_out" | grep -qi "no README" \
  && fail "survey-docs --readme must not say no README when Readme.md exists"
adrs_out=$(bash "$SURVEY" --adrs "$SURVFIX")
echo "$adrs_out" | grep -qx "docs/adr/0001-use-x.md" \
  || fail "survey-docs --adrs must list docs/adr/0001-use-x.md, got: $adrs_out"
echo "$adrs_out" | grep -Fi "TableHeadRenderer" \
  && fail "survey-docs --adrs must not treat TableHeadRenderer as ADR, got: $adrs_out"
scope_out=$(bash "$SURVEY" --claim-scope "$SURVFIX")
echo "$scope_out" | grep -qx "Readme.md" \
  || fail "survey-docs --claim-scope must include root Readme.md, got: $scope_out"
echo "$scope_out" | grep -qx "docs/Architecture.md" \
  || fail "survey-docs --claim-scope must include CapCase docs/Architecture.md, got: $scope_out"
echo "$scope_out" | grep -qx ".github/CONTRIBUTING.md" \
  || fail "survey-docs --claim-scope must include .github/CONTRIBUTING.md, got: $scope_out"
echo "$scope_out" | grep -E '^(examples/|.*\/examples\/)' \
  && fail "survey-docs --claim-scope must exclude examples/** by default, got: $scope_out"
opt_in=$(bash "$SURVEY" --claim-scope --include-examples "$SURVFIX")
echo "$opt_in" | grep -qx "examples/Button.md" \
  || fail "survey-docs --include-examples must list examples/Button.md, got: $opt_in"
ok "survey-docs.sh CapCase README + tight ADR + examples/** excluded"

# ─── Golden autopilot anchors (regression of decision table prose) ───────────
GOLDEN="$FIX/golden/autopilot-cases.tsv"
[[ -f "$GOLDEN" ]] || fail "missing golden TSV"
GCOUNT=0
while IFS=$'\t' read -r id signal mode path anchor || [[ -n "${id:-}" ]]; do
  [[ -z "${id:-}" || "$id" =~ ^# ]] && continue
  [[ "$id" == "id" ]] && continue
  GCOUNT=$((GCOUNT + 1))
  if ! grep -F -q -- "$anchor" "$SKILL_FILE" && ! grep -F -q -- "$anchor" "$MODES"; then
    fail "golden $id: anchor not found in SKILL/modes: $anchor"
  fi
done < "$GOLDEN"
[[ "$GCOUNT" -ge 8 ]] || fail "expected ≥8 golden cases, got $GCOUNT"
ok "golden autopilot anchors ($GCOUNT cases)"

# Explicit mode contracts that must not regress
for pair in \
  "Always-on non-writes:$MODES" \
  "Kind refinement:$MODES" \
  "Implementation bridge:$MODES" \
  "ArkGate bridge:$MODES" \
  "Knowledge dashboard:$MODES" \
  "from-zero:$SKILL_FILE" \
  "Code wins:$SKILL_FILE" \
  "Feature autopilot:$SKILL_FILE"
do
  text=${pair%%:*}
  file=${pair#*:}
  grep -F -q -- "$text" "$file" || fail "missing contract '$text' in $file"
done
ok "core mode contracts present"

# ─── Relative reference links from SKILL.md ──────────────────────────────────
# Extract markdown links to references/*.md
while IFS= read -r link; do
  rel=${link#references/}
  rel=${rel%%)*}
  rel=${rel%%#*}
  [[ -f "$SKILL_DIR/references/$rel" ]] || fail "SKILL.md broken link references/$rel"
done < <(grep -oE 'references/[a-zA-Z0-9._-]+\.md' "$SKILL_FILE" | sort -u)
ok "SKILL.md references/*.md links resolve"

# ─── Dashboard generator against mature fixture ──────────────────────────────
GEN="$ROOT/skills/documentation-manager/scripts/generate-docs-dashboard.sh"
if [[ -x "$GEN" || -f "$GEN" ]]; then
  chmod +x "$GEN" 2>/dev/null || true
  OUT="$FIX/mature-repo/docs/audit/generated/dashboard.html"
  rm -f "$OUT"
  bash "$GEN" "$FIX/mature-repo" >/dev/null
  [[ -f "$OUT" ]] || fail "dashboard not generated for mature-repo"
  grep -q "billing" "$OUT" || fail "dashboard missing billing feature"
  grep -q "invite" "$OUT" || fail "dashboard missing invite plan"
  grep -q "View only" "$OUT" || fail "dashboard missing View only banner"
  # status_class regression: Not Shipped must not be ok class alone — check helper via source
  if grep -q '\*shipped\*' "$GEN" && ! grep -q 'not\\ shipped\|not shipped' "$GEN"; then
    fail "status_class may false-positive on Not Shipped (need negate patterns)"
  fi
  ok "dashboard generator smoke on mature-repo"
  rm -rf "$FIX/mature-repo/docs/audit"
else
  fail "generate-docs-dashboard.sh missing"
fi

# ─── install.sh installs the WHOLE skill tree (hardening regression) ─────────
# Since v2.6.0 install.sh mirrors skills/documentation-manager/ recursively
# (SKILL.md + references/ + scripts/) — no per-file lists to drift.
for token in "SKILL_REL" "rsync" "--uninstall"; do
  grep -qF -- "$token" "$ROOT/install.sh" || fail "install.sh missing whole-tree install token: $token"
done
grep -q "template-telemetry.md" "$ROOT/install.sh" \
  && fail "install.sh must not fetch withdrawn template-telemetry.md"
ok "install.sh whole-tree install (skill ships its own references + scripts; telemetry withdrawn)"

# ─── install.sh + skill tree ship the runtime scripts (single source) ───────
for script in audit-claims.sh detect-stack.sh detect-packages.sh survey-docs.sh \
  generate-docs-dashboard.sh; do
  [[ -f "$SKILL_DIR/scripts/$script" ]] || fail "skill tree missing runtime script $script"
done
ok "runtime CLI ships inside the skill tree (npx included; install.sh mirrors the whole tree)"

# ─── Discovery procedure present ─────────────────────────────────────────────
DISC="$SKILL_DIR/references/skill-discovery.md"
[[ -f "$DISC" ]] || fail "missing references/skill-discovery.md"
grep -q "upgrade" "$DISC" || fail "skill-discovery missing upgrade guidance"
grep -q "version" "$DISC" || fail "skill-discovery missing version detection"
grep -q "Skill-runtime scripts" "$DISC" \
  || fail "skill-discovery missing Skill-runtime scripts (install path convention)"
# Single-source install: the skill tree ships its own scripts (no wipe order)
grep -q "no scripts/ wipe" "$DISC" \
  || fail "skill-discovery missing single-source no-wipe language"
grep -q "wipe order" "$ROOT/README.md" \
  || fail "README missing single-source no-wipe language"
if grep -F -q 'or `npx skills add pedroknigge/documentation-manager -y` (idempotent)' "$ROOT/README.md"; then
  fail "README Upgrade still claims install.sh or npx is interchangeable/idempotent"
fi
ok "skill-discovery procedure present"
ok "sync order honesty: npx first, then install.sh (wipe risk documented)"

# ─── Gemini / Antigravity classic-install anchors ───────────────────────────
for anchor in \
  ".gemini/skills" \
  ".gemini/config/skills" \
  ".gemini/antigravity/skills"
do
  grep -F -q -- "$anchor" "$ROOT/install.sh" || fail "install.sh missing Gemini path: $anchor"
done
grep -F -q ".gemini/skills" "$DISC" || fail "skill-discovery missing Gemini skills path"
grep -F -q ".gemini/skills" "$ROOT/README.md" || fail "README missing Gemini skills path"
ok "Gemini / Antigravity install anchors (install.sh + honesty)"

# ─── Polyglot stack detection anchors (Slice A) ──────────────────────────────
for anchor in \
  "Polyglot stack detection" \
  "pyproject.toml" \
  "go.mod" \
  "package.json" \
  "Inventory by stack" \
  "Docs layout guidance by stack"
do
  grep -F -q -- "$anchor" "$DISC" || fail "skill-discovery missing polyglot anchor: $anchor"
done
grep -F -q "Polyglot stack detection" "$MODES" || fail "modes.md missing Polyglot stack detection"
grep -F -q "Inventory by stack" "$MODES" || fail "modes.md missing Inventory by stack"
grep -F -q "Stack detection first" "$MODES" || fail "modes.md from-zero missing Stack detection first"
grep -F -q "Polyglot stack detection" "$SKILL_FILE" || fail "SKILL.md missing Polyglot stack detection"
grep -F -q "Polyglot stack detection" "$SKILL_DIR/references/quality-checklist.md" \
  || fail "quality-checklist missing Polyglot stack detection"
ok "polyglot stack detection anchors (discovery + modes + SKILL + QC)"

# ─── Monorepo hubs anchors (Slice B) ─────────────────────────────────────────
for anchor in \
  "Monorepo hubs" \
  "Package index" \
  "pnpm-workspace.yaml" \
  "go.work" \
  "Root hub = map" \
  "multi-package"
do
  grep -F -q -- "$anchor" "$DISC" || fail "skill-discovery missing monorepo anchor: $anchor"
done
grep -F -q "Monorepo hubs" "$MODES" || fail "modes.md missing Monorepo hubs"
grep -F -q "Package index" "$MODES" || fail "modes.md missing Package index"
grep -F -q "package non-writes" "$MODES" || fail "modes.md missing package non-writes"
grep -F -q "Monorepo hubs" "$SKILL_FILE" || fail "SKILL.md missing Monorepo hubs"
grep -F -q "Monorepo hubs" "$SKILL_DIR/references/quality-checklist.md" \
  || fail "quality-checklist missing Monorepo hubs"
grep -F -q "Package index" "$SKILL_DIR/references/agents-md-template.md" \
  || fail "agents-md-template missing Package index"
ok "monorepo hubs anchors (discovery + modes + SKILL + QC + hub template)"

# ─── Cold-start survey heuristic anchors (issue #11) ─────────────────────────
DISC="$SKILL_DIR/references/skill-discovery.md"
for anchor in \
  "Cold-start survey heuristics" \
  "Readme.md" \
  "*adr*" \
  "TableHeadRenderer" \
  "examples/**" \
  "survey-docs.sh"
do
  grep -F -q -- "$anchor" "$DISC" || fail "skill-discovery missing survey anchor: $anchor"
  grep -F -q -- "$anchor" "$MODES" || fail "modes.md missing survey anchor: $anchor"
done
grep -F -q "Cold-start survey heuristics" "$SKILL_FILE" \
  || fail "SKILL.md missing Cold-start survey heuristics"
grep -F -q "Readme.md" "$SKILL_DIR/references/quality-checklist.md" \
  || fail "quality-checklist missing case-insensitive Readme.md"
grep -F -q "*adr*" "$SKILL_DIR/references/quality-checklist.md" \
  || fail "quality-checklist missing *adr* ban"
grep -F -q "examples/**" "$SKILL_DIR/references/quality-checklist.md" \
  || fail "quality-checklist missing examples/** exclude"
ok "cold-start survey heuristic anchors (discovery + modes + SKILL + QC)"

# ─── Team governance anchors (Slice C) ───────────────────────────────────────
for f in team-governance.md team-owners-template.md team-approval-notes-template.md; do
  [[ -f "$SKILL_DIR/references/$f" ]] || fail "missing references/$f"
done
TG="$SKILL_DIR/references/team-governance.md"
for anchor in \
  "docs/team" \
  "OWNERS.md" \
  "approval-notes" \
  "create" \
  "link" \
  "Integrate-first" \
  "last approved" \
  "anti-wiki"
do
  grep -F -q -- "$anchor" "$TG" || fail "team-governance missing anchor: $anchor"
done
grep -F -q "Owner" "$SKILL_DIR/references/team-owners-template.md" || fail "team-owners-template missing Owner"
grep -F -q "Approved by" "$SKILL_DIR/references/team-approval-notes-template.md" \
  || fail "team-approval-notes-template missing Approved by"
grep -F -q "Team governance" "$MODES" || fail "modes.md missing Team governance"
grep -F -q "docs/team" "$MODES" || fail "modes.md missing docs/team"
grep -F -q "Team governance" "$SKILL_FILE" || fail "SKILL.md missing Team governance"
grep -F -q "docs/team" "$SKILL_FILE" || fail "SKILL.md missing docs/team"
grep -F -q "Team governance" "$SKILL_DIR/references/quality-checklist.md" \
  || fail "quality-checklist missing Team governance"
grep -F -q "docs/team/OWNERS.md" "$SKILL_DIR/references/agents-md-template.md" \
  || fail "agents-md-template missing docs/team/OWNERS.md"
ok "team governance anchors (templates + modes + SKILL + QC + hub)"

# ─── Template telemetry withdrawn (does not serve north star) ────────────────
[[ ! -f "$SKILL_DIR/references/template-telemetry.md" ]] \
  || fail "template-telemetry.md must stay withdrawn from skill tree"
[[ ! -f "$ROOT/scripts/template-telemetry.sh" ]] \
  || fail "template-telemetry.sh must stay withdrawn"
[[ ! -f "$SKILL_DIR/scripts/template-telemetry.sh" ]] \
  || fail "template-telemetry.sh must stay withdrawn from the skill tree"
grep -F -q "Template telemetry" "$MODES" \
  && fail "modes.md must not keep a Template telemetry procedure"
grep -F -q "Template telemetry" "$SKILL_FILE" \
  && fail "SKILL.md must not keep a Template telemetry rule"
grep -F -q "Template telemetry" "$SKILL_DIR/references/quality-checklist.md" \
  && fail "quality-checklist must not keep a Template telemetry section"
ok "template telemetry withdrawn from skill tree + modes + QC"

# ─── v2.0 adoption matrix + changelog + feature packs ────────────────────────
[[ -f "$ROOT/docs/adoption-matrix.md" ]] || fail "missing docs/adoption-matrix.md"
grep -q "Verified" "$ROOT/docs/adoption-matrix.md" || fail "adoption-matrix missing Verified token"
grep -q "ArkGate" "$ROOT/docs/adoption-matrix.md" || fail "adoption-matrix missing ArkGate pairing"
[[ -f "$ROOT/CHANGELOG.md" ]] || fail "missing CHANGELOG.md"
grep -q "2.0.0" "$ROOT/CHANGELOG.md" || fail "CHANGELOG.md missing 2.0.0"
grep -q "${VER}" "$ROOT/CHANGELOG.md" || fail "CHANGELOG.md missing current version ${VER}"
[[ -f "$ROOT/docs/features/tenx-v2-release/README.md" ]] || fail "missing tenx-v2-release feature pack"
[[ -f "$ROOT/docs/features/polyglot-mvp/README.md" ]] || fail "missing polyglot-mvp feature pack"
grep -q "Shipped" "$ROOT/docs/features/polyglot-mvp/README.md" || fail "polyglot-mvp pack not marked Shipped"
[[ -f "$ROOT/docs/features/monorepo-hubs/README.md" ]] || fail "missing monorepo-hubs feature pack"
grep -q "Shipped" "$ROOT/docs/features/monorepo-hubs/README.md" || fail "monorepo-hubs pack not marked Shipped"
[[ -f "$ROOT/docs/features/team-governance/README.md" ]] || fail "missing team-governance feature pack"
grep -q "Shipped" "$ROOT/docs/features/team-governance/README.md" || fail "team-governance pack not marked Shipped"
[[ -f "$ROOT/docs/features/template-telemetry/README.md" ]] || fail "missing template-telemetry feature pack"
grep -q "Withdrawn" "$ROOT/docs/features/template-telemetry/README.md" \
  || fail "template-telemetry pack must be marked Withdrawn"
[[ -f "$ROOT/docs/features/living-claims/README.md" ]] || fail "missing living-claims feature pack"
grep -q "Shipped" "$ROOT/docs/features/living-claims/README.md" || fail "living-claims pack not marked Shipped"
[[ -f "$ROOT/docs/features/go-nogo/README.md" ]] || fail "missing go-nogo feature pack"
grep -q "Shipped" "$ROOT/docs/features/go-nogo/README.md" || fail "go-nogo pack not marked Shipped"
grep -q "Shipped" "$ROOT/docs/plans/phase-2-bridge/README.md" \
  || fail "phase-2-bridge plan should mark slices shipped (grep Shipped)"
ok "adoption matrix + CHANGELOG + feature packs (incl. withdrawn telemetry + living-claims + go-nogo)"

# ─── Living claims CI audit entrypoint + fixtures (Knowledge OS first increment) ─
AUDIT="$ROOT/skills/documentation-manager/scripts/audit-claims.sh"
[[ -f "$AUDIT" ]] || fail "missing scripts/audit-claims.sh"
chmod +x "$AUDIT" 2>/dev/null || true
if grep -E -q '\b(curl|wget|nc)\b|https?://' "$AUDIT"; then
  fail "audit-claims.sh must not use network tools or URLs"
fi
[[ -f "$FIX/claims-pass/docs/audit/claims-matrix.md" ]] || fail "claims-pass missing matrix"
[[ -f "$FIX/claims-fail/docs/audit/claims-matrix.md" ]] || fail "claims-fail missing matrix"
[[ ! -f "$FIX/claims-none/docs/audit/claims-matrix.md" ]] || fail "claims-none must not have matrix"
if ! bash "$AUDIT" "$FIX/claims-pass" >/dev/null; then
  fail "audit-claims.sh must PASS on claims-pass fixture"
fi
if bash "$AUDIT" "$FIX/claims-fail" >/dev/null 2>&1; then
  fail "audit-claims.sh must FAIL on claims-fail (critical Contradicted)"
fi
if ! bash "$AUDIT" "$FIX/claims-none" >/dev/null 2>&1; then
  fail "audit-claims.sh must skip/warn exit 0 on claims-none"
fi
# --list-changed: light git helper; default matrix gate unchanged
grep -F -q -- "--list-changed" "$AUDIT" || fail "audit-claims.sh missing --list-changed"
grep -F -q -- "--list-claims" "$AUDIT" || fail "audit-claims.sh missing --list-claims"
TMPGIT="$(mktemp -d)"
git -C "$TMPGIT" init -q -b main
git -C "$TMPGIT" config user.email "audit-test@example.com"
git -C "$TMPGIT" config user.name "audit-test"
echo one > "$TMPGIT/tracked.txt"
git -C "$TMPGIT" add tracked.txt
git -C "$TMPGIT" commit -qm init
echo two >> "$TMPGIT/tracked.txt"
echo new > "$TMPGIT/untracked.txt"
CHANGED="$(bash "$AUDIT" --list-changed "$TMPGIT" || true)"
echo "$CHANGED" | grep -qx "tracked.txt" || fail "--list-changed must list dirty tracked.txt"
echo "$CHANGED" | grep -qx "untracked.txt" || fail "--list-changed must list untracked.txt"
if bash "$AUDIT" --base main "$TMPGIT" >/dev/null 2>&1; then
  fail "--base without a change-set helper must fail"
fi
rm -rf "$TMPGIT"

# --list-claims: change-set only (survey-heuristics-style fixture + temp git)
BCFIX="$FIX/claims-breadcrumbs"
[[ -f "$BCFIX/src/ok.ts" ]] || fail "claims-breadcrumbs missing src/ok.ts"
[[ -f "$BCFIX/src/malformed.ts" ]] || fail "claims-breadcrumbs missing src/malformed.ts"
[[ -f "$BCFIX/src/unknown-id.ts" ]] || fail "claims-breadcrumbs missing src/unknown-id.ts"
[[ -f "$BCFIX/src/untouched.ts" ]] || fail "claims-breadcrumbs missing src/untouched.ts"
[[ -f "$BCFIX/docs/audit/claims-matrix.md" ]] || fail "claims-breadcrumbs missing matrix"
setup_bc_git() {
  local dest="$1"
  mkdir -p "$dest"
  cp -R "$BCFIX/." "$dest/"
  git -C "$dest" init -q -b main
  git -C "$dest" config user.email "audit-test@example.com"
  git -C "$dest" config user.name "audit-test"
  git -C "$dest" add -A
  git -C "$dest" commit -qm init
}
BCGIT="$(mktemp -d)"
setup_bc_git "$BCGIT"
# committed valid breadcrumbs must not appear until the file is in the change set
clean_out="$(bash "$AUDIT" --list-claims "$BCGIT" 2>/dev/null || true)"
[[ -z "${clean_out// }" ]] || fail "--list-claims on clean tree must be empty, got: $clean_out"
# dirty only ok.ts — must not leak untouched.ts
printf '\n' >> "$BCGIT/src/ok.ts"
ok_out="$(bash "$AUDIT" --list-claims "$BCGIT" 2>/dev/null || true)"
echo "$ok_out" | grep -E -q '^src/ok\.ts:[0-9]+[[:space:]]+id=C-001[[:space:]]+parent=C-002[[:space:]]+plane=P1[[:space:]]+status=changed$' \
  || fail "--list-claims must report ok.ts fields, got: $ok_out"
ok_lines=$(printf '%s\n' "$ok_out" | grep -c . || true)
[[ "$ok_lines" -eq 1 ]] || fail "--list-claims dirty ok.ts must be exactly 1 row, got ($ok_lines): $ok_out"
echo "$ok_out" | grep -F "untouched.ts" \
  && fail "--list-claims must not list untouched.ts outside the change set, got: $ok_out"
echo "$ok_out" | grep -F "ok.py" \
  && fail "--list-claims must not list committed ok.py, got: $ok_out"
# untracked valid file is in the default change set
printf '%s\n' '// @claim id=C-002 plane=P2 status=adjusted' > "$BCGIT/src/new.ts"
new_out="$(bash "$AUDIT" --list-claims "$BCGIT" 2>/dev/null || true)"
echo "$new_out" | grep -F -q "src/new.ts" \
  || fail "--list-claims must list untracked new.ts, got: $new_out"
# malformed → exit 1 + HITL stderr; never invent
BCBAD="$(mktemp -d)"
setup_bc_git "$BCBAD"
printf '\n' >> "$BCBAD/src/malformed.ts"
bad_err="$(mktemp)"
bad_rc=0
bash "$AUDIT" --list-claims "$BCBAD" >/dev/null 2>"$bad_err" || bad_rc=$?
[[ "$bad_rc" -eq 1 ]] || fail "--list-claims malformed must exit 1, got $bad_rc"
grep -F -q "HITL" "$bad_err" || fail "--list-claims malformed must HITL on stderr, got: $(cat "$bad_err")"
grep -F -q "missing required field plane" "$bad_err" \
  || fail "--list-claims must HITL missing plane, got: $(cat "$bad_err")"
grep -F -q "invalid status=rewritten" "$bad_err" \
  || fail "--list-claims must HITL invalid status, got: $(cat "$bad_err")"
grep -F -q "two parent= keys" "$bad_err" \
  || fail "--list-claims must HITL two parent=, got: $(cat "$bad_err")"
grep -F -q "invalid plane=P4" "$bad_err" \
  || fail "--list-claims must HITL invalid plane, got: $(cat "$bad_err")"
# unknown id: print the breadcrumb; note missing matrix id; exit 0
BCUNK="$(mktemp -d)"
setup_bc_git "$BCUNK"
printf '\n' >> "$BCUNK/src/unknown-id.ts"
unk_err="$(mktemp)"
unk_rc=0
unk_out="$(bash "$AUDIT" --list-claims "$BCUNK" 2>"$unk_err")" || unk_rc=$?
[[ "$unk_rc" -eq 0 ]] || fail "--list-claims unknown id must exit 0, got $unk_rc"
echo "$unk_out" | grep -E -q '^src/unknown-id\.ts:[0-9]+[[:space:]]+id=C-999[[:space:]]+parent=-[[:space:]]+plane=P1[[:space:]]+status=changed$' \
  || fail "--list-claims must report C-999 as written, got: $unk_out"
grep -F -q "id=C-999" "$unk_err" && grep -F -q "not in matrix" "$unk_err" \
  || fail "--list-claims must note C-999 missing from matrix, got: $(cat "$unk_err")"
# --base: committed range vs main, not a tree walk
BCBASE="$(mktemp -d)"
setup_bc_git "$BCBASE"
git -C "$BCBASE" checkout -q -b feat
printf '\n' >> "$BCBASE/src/ok.py"
git -C "$BCBASE" add src/ok.py
git -C "$BCBASE" commit -qm feat
base_out="$(bash "$AUDIT" --list-claims --base main "$BCBASE" 2>/dev/null || true)"
echo "$base_out" | grep -F -q "src/ok.py" \
  || fail "--list-claims --base must list committed ok.py, got: $base_out"
echo "$base_out" | grep -F "untouched.ts" \
  && fail "--list-claims --base must not walk the tree, got: $base_out"
# --base: commit this clone can see; empty-tree / missing / tree → exit 2 (not git 128)
EMPTY_TREE="4b825dc642cb6eb9a060e54bf8d69288fbee4904"
HEAD_TREE="$(git -C "$BCBASE" rev-parse 'HEAD^{tree}')"
base_err="$(mktemp)"
assert_base_exit2() {
  local helper="$1" ref="$2" label="$3"
  local rc=0
  bash "$AUDIT" "$helper" --base "$ref" "$BCBASE" >/dev/null 2>"$base_err" || rc=$?
  [[ "$rc" -eq 2 ]] || fail "$label must exit 2, got $rc stderr=$(cat "$base_err")"
  grep -F -q "HITL" "$base_err" || fail "$label must HITL, got: $(cat "$base_err")"
  grep -F -q "fatal:" "$base_err" && fail "$label must not leak git fatal, got: $(cat "$base_err")"
  grep -F -q "Leave --base off" "$base_err" \
    || fail "$label must mention dirty-tree fallback, got: $(cat "$base_err")"
}
assert_base_exit2 --list-changed "$EMPTY_TREE" "--list-changed --base empty-tree"
assert_base_exit2 --list-claims "$EMPTY_TREE" "--list-claims --base empty-tree"
assert_base_exit2 --list-changed "definitely-not-a-ref" "--list-changed --base missing ref"
assert_base_exit2 --list-changed "$HEAD_TREE" "--list-changed --base tree object"
list_base_out="$(bash "$AUDIT" --list-changed --base main "$BCBASE" 2>/dev/null || true)"
echo "$list_base_out" | grep -qx "src/ok.py" \
  || fail "--list-changed --base main must still list src/ok.py, got: $list_base_out"
rm -rf "$BCGIT" "$BCBAD" "$BCUNK" "$BCBASE" "$bad_err" "$unk_err" "$base_err"
ok "--list-claims change-set only + HITL + matrix note"

# --upsert-claims: write-back loop on the same change-set / fixture
grep -F -q -- "--upsert-claims" "$AUDIT" || fail "audit-claims.sh missing --upsert-claims"
# existing id: update Action touch/status; never overwrite Verdict / Claim
BCUP="$(mktemp -d)"
setup_bc_git "$BCUP"
printf '\n' >> "$BCUP/src/ok.ts"
up_out="$(bash "$AUDIT" --upsert-claims "$BCUP" 2>/dev/null || true)"
echo "$up_out" | grep -E -q '^upsert[[:space:]]+update[[:space:]]+id=C-001[[:space:]]+src/ok\.ts:[0-9]+[[:space:]]+status=changed$' \
  || fail "--upsert-claims must update C-001, got: $up_out"
c001="$(grep -F '| C-001 ' "$BCUP/docs/audit/claims-matrix.md")"
echo "$c001" | grep -F -q "| OK |" || fail "--upsert-claims must keep C-001 Verdict=OK, got: $c001"
echo "$c001" | grep -F -q "Checkout export exists" || fail "--upsert-claims must keep C-001 Claim, got: $c001"
echo "$c001" | grep -E -q 'touched src/ok\.ts:[0-9]+ status=changed' \
  || fail "--upsert-claims must record touch/status on C-001, got: $c001"
echo "$c001" | grep -E -q 'hold|escalate|break|for-review' \
  && fail "--upsert-claims must not invent Haken verdicts, got: $c001"
c002="$(grep -F '| C-002 ' "$BCUP/docs/audit/claims-matrix.md")"
echo "$c002" | grep -F -q "| keep |" || fail "--upsert-claims must not touch untouched C-002, got: $c002"
# new id: insert safe defaults + captain note
BCNEW="$(mktemp -d)"
setup_bc_git "$BCNEW"
printf '\n' >> "$BCNEW/src/unknown-id.ts"
new_up="$(bash "$AUDIT" --upsert-claims "$BCNEW" 2>/dev/null || true)"
echo "$new_up" | grep -E -q '^upsert[[:space:]]+insert[[:space:]]+id=C-999[[:space:]]+src/unknown-id\.ts:[0-9]+[[:space:]]+status=changed$' \
  || fail "--upsert-claims must insert C-999, got: $new_up"
c999="$(grep -F '| C-999 ' "$BCNEW/docs/audit/claims-matrix.md")"
echo "$c999" | grep -F -q "| Unverifiable |" || fail "--upsert-claims new id must be Unverifiable, got: $c999"
echo "$c999" | grep -F -q "| normal |" || fail "--upsert-claims new id must be severity=normal, got: $c999"
echo "$c999" | grep -F -q "captain" || fail "--upsert-claims new id must note captain, got: $c999"
echo "$c999" | grep -F -q "| OK |" && fail "--upsert-claims must not invent Verdict=OK for new id, got: $c999"
# change-set only: dirty ok.ts must not upsert untouched.ts location
echo "$c001" | grep -F "untouched.ts" \
  && fail "--upsert-claims must not write untouched.ts outside the change set, got: $c001"
# conflicting breadcrumbs / newer mtime must not date-win
BCCON="$(mktemp -d)"
setup_bc_git "$BCCON"
before_con="$(cat "$BCCON/docs/audit/claims-matrix.md")"
printf '\n' >> "$BCCON/src/ok.ts"
printf '\n' >> "$BCCON/src/untouched.ts"
touch -t 202001010000 "$BCCON/src/ok.ts"
touch -t 202612312359 "$BCCON/src/untouched.ts"
con_err="$(mktemp)"
con_rc=0
bash "$AUDIT" --upsert-claims "$BCCON" >/dev/null 2>"$con_err" || con_rc=$?
[[ "$con_rc" -eq 1 ]] || fail "--upsert-claims conflict must exit 1, got $con_rc"
grep -F -q "HITL" "$con_err" && grep -F -q "refuse overwrite" "$con_err" \
  || fail "--upsert-claims conflict must HITL refuse overwrite, got: $(cat "$con_err")"
grep -F -q "not date-wins" "$con_err" \
  || fail "--upsert-claims conflict must say not date-wins, got: $(cat "$con_err")"
[[ "$(cat "$BCCON/docs/audit/claims-matrix.md")" == "$before_con" ]] \
  || fail "--upsert-claims conflict must not write C-001 (no date-wins)"
# existing id, breadcrumb path ≠ Anchor → HITL refuse
BCMIS="$(mktemp -d)"
setup_bc_git "$BCMIS"
before_mis="$(cat "$BCMIS/docs/audit/claims-matrix.md")"
printf '\n' >> "$BCMIS/src/untouched.ts"
mis_err="$(mktemp)"
mis_rc=0
bash "$AUDIT" --upsert-claims "$BCMIS" >/dev/null 2>"$mis_err" || mis_rc=$?
[[ "$mis_rc" -eq 1 ]] || fail "--upsert-claims anchor mismatch must exit 1, got $mis_rc"
grep -F -q "existing anchor=" "$mis_err" \
  || fail "--upsert-claims anchor mismatch must HITL, got: $(cat "$mis_err")"
[[ "$(cat "$BCMIS/docs/audit/claims-matrix.md")" == "$before_mis" ]] \
  || fail "--upsert-claims anchor mismatch must not overwrite C-001"
# malformed → no write
BCMAL="$(mktemp -d)"
setup_bc_git "$BCMAL"
before_mal="$(cat "$BCMAL/docs/audit/claims-matrix.md")"
printf '\n' >> "$BCMAL/src/malformed.ts"
mal_rc=0
bash "$AUDIT" --upsert-claims "$BCMAL" >/dev/null 2>/dev/null || mal_rc=$?
[[ "$mal_rc" -eq 1 ]] || fail "--upsert-claims malformed must exit 1, got $mal_rc"
[[ "$(cat "$BCMAL/docs/audit/claims-matrix.md")" == "$before_mal" ]] \
  || fail "--upsert-claims malformed must not write the matrix"
# missing matrix: create SSOT + insert from breadcrumb id (never invent)
BCABS="$(mktemp -d)"
setup_bc_git "$BCABS"
rm -f "$BCABS/docs/audit/claims-matrix.md"
printf '\n' >> "$BCABS/src/unknown-id.ts"
abs_err="$(mktemp)"
abs_rc=0
abs_out="$(bash "$AUDIT" --upsert-claims "$BCABS" 2>"$abs_err")" || abs_rc=$?
[[ "$abs_rc" -eq 0 ]] || fail "--upsert-claims missing matrix must exit 0, got $abs_rc"
[[ -f "$BCABS/docs/audit/claims-matrix.md" ]] || fail "--upsert-claims must create missing matrix"
grep -F -q "created matrix" "$abs_err" || fail "--upsert-claims must note created matrix, got: $(cat "$abs_err")"
echo "$abs_out" | grep -F -q "insert" && echo "$abs_out" | grep -F -q "id=C-999" \
  || fail "--upsert-claims created matrix must insert C-999, got: $abs_out"
grep -F '| C-001 ' "$BCABS/docs/audit/claims-matrix.md" \
  && fail "--upsert-claims must not invent C-001 when it is not in the change set"
rm -rf "$BCUP" "$BCNEW" "$BCCON" "$BCMIS" "$BCMAL" "$BCABS" "$con_err" "$mis_err" "$abs_err"
ok "--upsert-claims write-back + HITL refuse + no date-wins"

# --record-haken: §6.7 on the same change-set / fixture
grep -F -q -- "--record-haken" "$AUDIT" || fail "audit-claims.sh missing --record-haken"
[[ -f "$BCFIX/src/haken-hold.ts" ]] || fail "claims-breadcrumbs missing src/haken-hold.ts"
[[ -f "$BCFIX/src/haken-child.ts" ]] || fail "claims-breadcrumbs missing src/haken-child.ts"
[[ -f "$BCFIX/src/haken-released.ts" ]] || fail "claims-breadcrumbs missing src/haken-released.ts"
[[ -f "$BCFIX/src/haken-new.ts" ]] || fail "claims-breadcrumbs missing src/haken-new.ts"
# hold: adjusted child, parent not released in the set
BCHOLD="$(mktemp -d)"
setup_bc_git "$BCHOLD"
printf '\n' >> "$BCHOLD/src/haken-hold.ts"
hold_out="$(bash "$AUDIT" --record-haken "$BCHOLD" 2>/dev/null || true)"
echo "$hold_out" | grep -E -q '^haken[[:space:]]+record[[:space:]]+id=C-010[[:space:]]+src/haken-hold\.ts:[0-9]+[[:space:]]+parent=C-002[[:space:]]+hold$' \
  || fail "--record-haken must record hold for C-010, got: $hold_out"
c010="$(grep -F '| C-010 ' "$BCHOLD/docs/audit/claims-matrix.md")"
echo "$c010" | grep -F -q "| OK |" || fail "--record-haken must keep C-010 Verdict=OK, got: $c010"
echo "$c010" | grep -E -q 'haken=hold parent=C-002 evidence=src/haken-hold\.ts:[0-9]+' \
  || fail "--record-haken must write Action haken=hold for C-010, got: $c010"
echo "$c010" | grep -E -q 'escalate|break|for-review' \
  && fail "--record-haken must not invent escalate/break/for-review on hold, got: $c010"
echo "$c010" | grep -F "haken-child.ts" \
  && fail "--record-haken must not walk to haken-child.ts, got: $c010"
c001_hold="$(grep -F '| C-001 ' "$BCHOLD/docs/audit/claims-matrix.md")"
echo "$c001_hold" | grep -F -q "| keep |" || fail "--record-haken must not touch untouched C-001, got: $c001_hold"
# for-review: parent released in the set (child + released parent dirty)
BCFR="$(mktemp -d)"
setup_bc_git "$BCFR"
printf '\n' >> "$BCFR/src/haken-child.ts"
printf '\n' >> "$BCFR/src/haken-released.ts"
fr_out="$(bash "$AUDIT" --record-haken "$BCFR" 2>/dev/null || true)"
echo "$fr_out" | grep -E -q '^haken[[:space:]]+record[[:space:]]+id=C-011[[:space:]]+src/haken-child\.ts:[0-9]+[[:space:]]+parent=C-012[[:space:]]+for-review$' \
  || fail "--record-haken must record for-review for C-011, got: $fr_out"
echo "$fr_out" | grep -F "id=C-012" \
  && fail "--record-haken must not record a token on released parent C-012, got: $fr_out"
c011="$(grep -F '| C-011 ' "$BCFR/docs/audit/claims-matrix.md")"
echo "$c011" | grep -F -q "| OK |" || fail "--record-haken must keep C-011 Verdict=OK, got: $c011"
echo "$c011" | grep -E -q 'haken=for-review parent=C-012 evidence=src/haken-child\.ts:[0-9]+' \
  || fail "--record-haken must write Action for-review for C-011, got: $c011"
c012="$(grep -F '| C-012 ' "$BCFR/docs/audit/claims-matrix.md")"
echo "$c012" | grep -E -q 'hold|escalate|break|for-review' \
  && fail "--record-haken must not write Haken on parent-only C-012, got: $c012"
# Haken column present → write token there; Verdict stays
BCCOL="$(mktemp -d)"
setup_bc_git "$BCCOL"
awk '
  /^\| ID \|/ { print "| ID | Claim | Source doc | Code evidence | Anchor | Severity | Verdict | Haken | Action |"; next }
  /^\|----/ { print "|----|-------|------------|---------------|--------|----------|---------|-------|--------|"; next }
  /^\| C-/ {
    sub(/\| keep \|$/, "|  | keep |")
    print
    next
  }
  { print }
' "$BCCOL/docs/audit/claims-matrix.md" > "$BCCOL/docs/audit/claims-matrix.md.tmp"
mv "$BCCOL/docs/audit/claims-matrix.md.tmp" "$BCCOL/docs/audit/claims-matrix.md"
printf '\n' >> "$BCCOL/src/haken-hold.ts"
col_out="$(bash "$AUDIT" --record-haken "$BCCOL" 2>/dev/null || true)"
echo "$col_out" | grep -F -q "hold" || fail "--record-haken Haken-col must still record hold, got: $col_out"
c010c="$(grep -F '| C-010 ' "$BCCOL/docs/audit/claims-matrix.md")"
echo "$c010c" | grep -F -q "| OK |" || fail "--record-haken Haken-col must keep Verdict=OK, got: $c010c"
echo "$c010c" | grep -E -q '\| hold \|' || fail "--record-haken must fill existing Haken column, got: $c010c"
# ambiguous s≈f(q) (changed child, parent not released) → HITL, no write
BCHITL="$(mktemp -d)"
setup_bc_git "$BCHITL"
before_hitl="$(cat "$BCHITL/docs/audit/claims-matrix.md")"
printf '\n' >> "$BCHITL/src/ok.ts"
hitl_err="$(mktemp)"
hitl_rc=0
bash "$AUDIT" --record-haken "$BCHITL" >/dev/null 2>"$hitl_err" || hitl_rc=$?
[[ "$hitl_rc" -eq 1 ]] || fail "--record-haken ambiguous must exit 1, got $hitl_rc"
grep -F -q "HITL" "$hitl_err" && grep -F -q "escalate vs break" "$hitl_err" \
  || fail "--record-haken ambiguous must HITL escalate vs break, got: $(cat "$hitl_err")"
grep -F -q "id=C-001" "$hitl_err" || fail "--record-haken ambiguous must name C-001, got: $(cat "$hitl_err")"
[[ "$(cat "$BCHITL/docs/audit/claims-matrix.md")" == "$before_hitl" ]] \
  || fail "--record-haken ambiguous must not write the matrix"
# captain Action haken= disagrees → HITL, no overwrite
BCCAP="$(mktemp -d)"
setup_bc_git "$BCCAP"
awk '
  /^\| C-010 / { gsub(/\| keep \|/, "| keep · haken=break |") }
  { print }
' "$BCCAP/docs/audit/claims-matrix.md" > "$BCCAP/docs/audit/claims-matrix.md.tmp"
mv "$BCCAP/docs/audit/claims-matrix.md.tmp" "$BCCAP/docs/audit/claims-matrix.md"
before_cap="$(cat "$BCCAP/docs/audit/claims-matrix.md")"
printf '\n' >> "$BCCAP/src/haken-hold.ts"
cap_err="$(mktemp)"
cap_rc=0
bash "$AUDIT" --record-haken "$BCCAP" >/dev/null 2>"$cap_err" || cap_rc=$?
[[ "$cap_rc" -eq 1 ]] || fail "--record-haken captain disagree must exit 1, got $cap_rc"
grep -F -q "existing haken=break" "$cap_err" && grep -F -q "proposed=hold" "$cap_err" \
  || fail "--record-haken captain disagree must HITL, got: $(cat "$cap_err")"
grep -F -q "not date-wins" "$cap_err" \
  || fail "--record-haken captain disagree must say not date-wins, got: $(cat "$cap_err")"
[[ "$(cat "$BCCAP/docs/audit/claims-matrix.md")" == "$before_cap" ]] \
  || fail "--record-haken captain disagree must not overwrite C-010"
# insert new id + hold
BCINS="$(mktemp -d)"
setup_bc_git "$BCINS"
printf '\n' >> "$BCINS/src/haken-new.ts"
ins_out="$(bash "$AUDIT" --record-haken "$BCINS" 2>/dev/null || true)"
echo "$ins_out" | grep -E -q '^haken[[:space:]]+insert[[:space:]]+id=C-998[[:space:]]+src/haken-new\.ts:[0-9]+[[:space:]]+parent=C-002[[:space:]]+hold$' \
  || fail "--record-haken must insert C-998 hold, got: $ins_out"
c998="$(grep -F '| C-998 ' "$BCINS/docs/audit/claims-matrix.md")"
echo "$c998" | grep -F -q "| Unverifiable |" || fail "--record-haken new id must be Unverifiable, got: $c998"
echo "$c998" | grep -F -q "haken=hold" || fail "--record-haken new id must note haken=hold, got: $c998"
echo "$c998" | grep -F -q "| OK |" && fail "--record-haken must not invent Verdict=OK for new id, got: $c998"
# no parent trigger: dirty ok.py only → no write
BCNOP="$(mktemp -d)"
setup_bc_git "$BCNOP"
before_nop="$(cat "$BCNOP/docs/audit/claims-matrix.md")"
printf '\n' >> "$BCNOP/src/ok.py"
nop_out="$(bash "$AUDIT" --record-haken "$BCNOP" 2>/dev/null || true)"
[[ -z "${nop_out// }" ]] || fail "--record-haken parent-only must be empty stdout, got: $nop_out"
[[ "$(cat "$BCNOP/docs/audit/claims-matrix.md")" == "$before_nop" ]] \
  || fail "--record-haken parent-only must not write the matrix"
# malformed → no write
BCMH="$(mktemp -d)"
setup_bc_git "$BCMH"
before_mh="$(cat "$BCMH/docs/audit/claims-matrix.md")"
printf '\n' >> "$BCMH/src/malformed.ts"
mh_rc=0
bash "$AUDIT" --record-haken "$BCMH" >/dev/null 2>/dev/null || mh_rc=$?
[[ "$mh_rc" -eq 1 ]] || fail "--record-haken malformed must exit 1, got $mh_rc"
[[ "$(cat "$BCMH/docs/audit/claims-matrix.md")" == "$before_mh" ]] \
  || fail "--record-haken malformed must not write the matrix"
# conflicting breadcrumbs / newer mtime must not date-win
BCDC="$(mktemp -d)"
setup_bc_git "$BCDC"
before_dc="$(cat "$BCDC/docs/audit/claims-matrix.md")"
printf '\n' >> "$BCDC/src/ok.ts"
printf '\n' >> "$BCDC/src/untouched.ts"
touch -t 202001010000 "$BCDC/src/ok.ts"
touch -t 202612312359 "$BCDC/src/untouched.ts"
dc_err="$(mktemp)"
dc_rc=0
bash "$AUDIT" --record-haken "$BCDC" >/dev/null 2>"$dc_err" || dc_rc=$?
[[ "$dc_rc" -eq 1 ]] || fail "--record-haken conflict must exit 1, got $dc_rc"
grep -F -q "HITL" "$dc_err" && grep -F -q "not date-wins" "$dc_err" \
  || fail "--record-haken conflict must HITL not date-wins, got: $(cat "$dc_err")"
[[ "$(cat "$BCDC/docs/audit/claims-matrix.md")" == "$before_dc" ]] \
  || fail "--record-haken conflict must not write (no date-wins)"
rm -rf "$BCHOLD" "$BCFR" "$BCCOL" "$BCHITL" "$BCCAP" "$BCINS" "$BCNOP" "$BCMH" "$BCDC" \
  "$hitl_err" "$cap_err" "$dc_err"
ok "--record-haken hold/for-review + HITL refuse + no date-wins"

# --cascade-recommend: §6.9 list on the same change-set / fixture (no write, no walker)
grep -F -q -- "--cascade-recommend" "$AUDIT" || fail "audit-claims.sh missing --cascade-recommend"
# parent released + child in set → for-review + §6.9 (agent); matrix unchanged
BCCR="$(mktemp -d)"
setup_bc_git "$BCCR"
before_cr="$(cat "$BCCR/docs/audit/claims-matrix.md")"
printf '\n' >> "$BCCR/src/haken-child.ts"
printf '\n' >> "$BCCR/src/haken-released.ts"
cr_err="$(mktemp)"
cr_out="$(bash "$AUDIT" --cascade-recommend "$BCCR" 2>"$cr_err")" || true
echo "$cr_out" | grep -E -q '^cascade[[:space:]]+recommend[[:space:]]+parent=C-012[[:space:]]+child=C-011[[:space:]]+src/haken-child\.ts:[0-9]+[[:space:]]+for-review$' \
  || fail "--cascade-recommend must list C-012 → C-011 for-review, got: $cr_out"
echo "$cr_out" | grep -F -q "Recommend review: agent" \
  || fail "--cascade-recommend must emit §6.9 audience=agent, got: $cr_out"
echo "$cr_out" | grep -F -q "Trigger: cascade" \
  || fail "--cascade-recommend must emit Trigger: cascade, got: $cr_out"
echo "$cr_out" | grep -F -q "Class: for-review" \
  || fail "--cascade-recommend must emit Class: for-review, got: $cr_out"
echo "$cr_out" | grep -E -q 'Pointers:.*src/haken-child\.ts:[0-9]+' \
  || fail "--cascade-recommend must pointer child evidence, got: $cr_out"
echo "$cr_out" | grep -E -q 'Pointers:.*src/haken-released\.ts:[0-9]+' \
  || fail "--cascade-recommend must pointer parent evidence, got: $cr_out"
echo "$cr_out" | grep -F -q "parent=C-012" \
  || fail "--cascade-recommend must pointer parent=C-012, got: $cr_out"
echo "$cr_out" | grep -F -q "modes.md §6.9" \
  || fail "--cascade-recommend must pointer §6.9, got: $cr_out"
echo "$cr_out" | grep -E -q 'hold|escalate|break' \
  && fail "--cascade-recommend must not invent hold/escalate/break, got: $cr_out"
echo "$cr_out" | grep -F "haken-hold.ts" \
  && fail "--cascade-recommend must not walk to haken-hold.ts, got: $cr_out"
grep -F -q "not listed" "$cr_err" && grep -F -q "no repo-wide" "$cr_err" \
  || fail "--cascade-recommend must document the set-only gap, got: $(cat "$cr_err")"
[[ "$(cat "$BCCR/docs/audit/claims-matrix.md")" == "$before_cr" ]] \
  || fail "--cascade-recommend must not write the matrix"
# parent released, child not in the set → no invent / no grep
BCPAR="$(mktemp -d)"
setup_bc_git "$BCPAR"
before_par="$(cat "$BCPAR/docs/audit/claims-matrix.md")"
printf '\n' >> "$BCPAR/src/haken-released.ts"
par_err="$(mktemp)"
par_out="$(bash "$AUDIT" --cascade-recommend "$BCPAR" 2>"$par_err")" || true
echo "$par_out" | grep -F "C-011" \
  && fail "--cascade-recommend parent-only must not invent C-011, got: $par_out"
echo "$par_out" | grep -F "haken-child.ts" \
  && fail "--cascade-recommend parent-only must not grep haken-child.ts, got: $par_out"
echo "$par_out" | grep -F "for-review" \
  && fail "--cascade-recommend parent-only must not emit for-review, got: $par_out"
grep -F -q "not listed" "$par_err" \
  || fail "--cascade-recommend parent-only must document the gap, got: $(cat "$par_err")"
[[ "$(cat "$BCPAR/docs/audit/claims-matrix.md")" == "$before_par" ]] \
  || fail "--cascade-recommend parent-only must not write the matrix"
# child in set, parent not released in the set → no for-review
BCCLD="$(mktemp -d)"
setup_bc_git "$BCCLD"
printf '\n' >> "$BCCLD/src/haken-child.ts"
cld_out="$(bash "$AUDIT" --cascade-recommend "$BCCLD" 2>/dev/null || true)"
echo "$cld_out" | grep -F "for-review" \
  && fail "--cascade-recommend child-only must not treat parent as released, got: $cld_out"
# hold child + adjusted parent in set → parent not released
BCHLD="$(mktemp -d)"
setup_bc_git "$BCHLD"
printf '\n' >> "$BCHLD/src/haken-hold.ts"
printf '\n' >> "$BCHLD/src/ok.py"
hld_out="$(bash "$AUDIT" --cascade-recommend "$BCHLD" 2>/dev/null || true)"
echo "$hld_out" | grep -F "for-review" \
  && fail "--cascade-recommend must not for-review when parent is adjusted, got: $hld_out"
# malformed → HITL, no invent
BCMCR="$(mktemp -d)"
setup_bc_git "$BCMCR"
printf '\n' >> "$BCMCR/src/malformed.ts"
mcr_rc=0
bash "$AUDIT" --cascade-recommend "$BCMCR" >/dev/null 2>/dev/null || mcr_rc=$?
[[ "$mcr_rc" -eq 1 ]] || fail "--cascade-recommend malformed must exit 1, got $mcr_rc"
# conflicting breadcrumbs / newer mtime must not date-win
BCCRC="$(mktemp -d)"
setup_bc_git "$BCCRC"
printf '\n' >> "$BCCRC/src/haken-child.ts"
printf '\n' >> "$BCCRC/src/haken-released.ts"
printf '\n// @claim id=C-011 parent=C-012 plane=P0 status=changed\n' >> "$BCCRC/src/haken-released.ts"
touch -t 202001010000 "$BCCRC/src/haken-child.ts"
touch -t 202612312359 "$BCCRC/src/haken-released.ts"
crc_err="$(mktemp)"
crc_rc=0
crc_out="$(bash "$AUDIT" --cascade-recommend "$BCCRC" 2>"$crc_err")" || crc_rc=$?
[[ "$crc_rc" -eq 1 ]] || fail "--cascade-recommend conflict must exit 1, got $crc_rc"
grep -F -q "HITL" "$crc_err" && grep -F -q "not date-wins" "$crc_err" \
  || fail "--cascade-recommend conflict must HITL not date-wins, got: $(cat "$crc_err")"
echo "$crc_out" | grep -F "child=C-011" \
  && fail "--cascade-recommend conflict must not pick a winner, got: $crc_out"
rm -rf "$BCCR" "$BCPAR" "$BCCLD" "$BCHLD" "$BCMCR" "$BCCRC" "$cr_err" "$par_err" "$crc_err"
ok "--cascade-recommend for-review + set-only gap + HITL refuse + no date-wins"

# --group-by provenance: opt-in report; never invent owner from git; no write
grep -F -q -- "--group-by provenance" "$AUDIT" || fail "audit-claims.sh missing --group-by provenance"
PROV="$(mktemp -d)"
git -C "$PROV" init -q -b main
git -C "$PROV" config user.email "alice@example.com"
git -C "$PROV" config user.name "Alice Human"
mkdir -p "$PROV/docs/audit" "$PROV/.github"
cat > "$PROV/docs/owned.md" <<'EOF'
---
owner: alice
---
# Owned
EOF
echo orphan > "$PROV/docs/orphan.md"
echo codeowned > "$PROV/docs/codeowned.md"
echo '# Claims matrix

| ID | Claim | Source doc | Anchor | Severity | Verdict | Steward | Action |
|----|-------|------------|--------|----------|---------|---------|--------|
| C-001 | x | docs/stewarded.md | `anchor.path=docs/stewarded.md` | normal | Missing | steward-bob | keep |
' > "$PROV/docs/audit/claims-matrix.md"
echo stewarded > "$PROV/docs/stewarded.md"
printf '%s\n' '/docs/codeowned.md @docs-team' > "$PROV/.github/CODEOWNERS"
git -C "$PROV" add -A
git -C "$PROV" commit -qm init
# bot last-author on orphan (AS-IS only — must not become owner)
git -C "$PROV" config user.email "41898282+github-actions[bot]@users.noreply.github.com"
git -C "$PROV" config user.name "github-actions[bot]"
echo dirty-bot >> "$PROV/docs/orphan.md"
git -C "$PROV" add docs/orphan.md
git -C "$PROV" commit -qm bot
# dirty the owned + codeowned + stewarded files so they enter the default change set
printf '\n' >> "$PROV/docs/owned.md"
printf '\n' >> "$PROV/docs/codeowned.md"
printf '\n' >> "$PROV/docs/stewarded.md"
printf '\n' >> "$PROV/docs/orphan.md"
echo untracked > "$PROV/docs/untracked.md"
before_owned="$(cat "$PROV/docs/owned.md")"
before_matrix="$(cat "$PROV/docs/audit/claims-matrix.md")"
prov_err="$(mktemp)"
prov_rc=0
prov_out="$(bash "$AUDIT" --group-by provenance "$PROV" 2>"$prov_err")" || prov_rc=$?
[[ "$prov_rc" -eq 0 ]] || fail "--group-by provenance must exit 0, got $prov_rc stderr=$(cat "$prov_err")"
echo "$prov_out" | grep -E -q '^provenance[[:space:]]+path=docs/owned\.md[[:space:]]+owner=alice[[:space:]]+owner_src=frontmatter[[:space:]]+first=human[[:space:]]+last=human[[:space:]]+action=keep$' \
  || fail "--group-by provenance must report frontmatter owner alice, got: $prov_out"
echo "$prov_out" | grep -E -q '^provenance[[:space:]]+path=docs/stewarded\.md[[:space:]]+owner=steward-bob[[:space:]]+owner_src=steward' \
  || fail "--group-by provenance must report claim steward, got: $prov_out"
echo "$prov_out" | grep -E -q '^provenance[[:space:]]+path=docs/codeowned\.md[[:space:]]+owner=@docs-team[[:space:]]+owner_src=codeowners' \
  || fail "--group-by provenance must report CODEOWNERS, got: $prov_out"
echo "$prov_out" | grep -E -q '^provenance[[:space:]]+path=docs/orphan\.md[[:space:]]+owner=-[[:space:]]+owner_src=-[[:space:]]+first=human[[:space:]]+last=bot/agent[[:space:]]+action=propose-owner-or-archive$' \
  || fail "--group-by provenance must orphan + bot last bucket, not invent owner from git, got: $prov_out"
echo "$prov_out" | grep -E -q '^provenance[[:space:]]+path=docs/untracked\.md[[:space:]]+owner=-[[:space:]]+owner_src=-[[:space:]]+first=unknown[[:space:]]+last=unknown[[:space:]]+action=propose-owner-or-archive$' \
  || fail "--group-by provenance untracked must be unknown, got: $prov_out"
echo "$prov_out" | grep -E -q '^group[[:space:]]+owner=alice[[:space:]]+owner_src=frontmatter' \
  || fail "--group-by provenance must group by TO-BE owner, got: $prov_out"
echo "$prov_out" | grep -E -q '^git[[:space:]]+first=human[[:space:]]+n=' \
  || fail "--group-by provenance must emit git first buckets, got: $prov_out"
echo "$prov_out" | grep -F "owner=github-actions" \
  && fail "--group-by provenance must not invent owner from git, got: $prov_out"
echo "$prov_out" | grep -F "alice@example.com" \
  && fail "--group-by provenance must not dump raw email as a bucket, got: $prov_out"
[[ "$(cat "$PROV/docs/owned.md")" == "$before_owned" ]] \
  || fail "--group-by provenance must not write owner into files"
[[ "$(cat "$PROV/docs/audit/claims-matrix.md")" == "$before_matrix" ]] \
  || fail "--group-by provenance must not write the matrix (Missing stays Missing)"
# change-set only: clean tree must not list committed files
git -C "$PROV" checkout -q -- docs/owned.md docs/codeowned.md docs/stewarded.md docs/orphan.md
rm -f "$PROV/docs/untracked.md"
clean_prov="$(bash "$AUDIT" --group-by provenance "$PROV" 2>/dev/null || true)"
echo "$clean_prov" | grep -F "path=docs/owned.md" \
  && fail "--group-by provenance on clean tree must not walk, got: $clean_prov"
# usage
bad_gb=0
bash "$AUDIT" --group-by "$PROV" >/dev/null 2>/dev/null || bad_gb=$?
[[ "$bad_gb" -eq 2 ]] || fail "--group-by without provenance must exit 2, got $bad_gb"
bad_gb2=0
bash "$AUDIT" --group-by owners "$PROV" >/dev/null 2>/dev/null || bad_gb2=$?
[[ "$bad_gb2" -eq 2 ]] || fail "--group-by owners must exit 2, got $bad_gb2"
# mutually exclusive
bad_mx=0
bash "$AUDIT" --group-by provenance --list-changed "$PROV" >/dev/null 2>/dev/null || bad_mx=$?
[[ "$bad_mx" -eq 2 ]] || fail "--group-by provenance + --list-changed must be exclusive, got $bad_mx"
rm -rf "$PROV" "$prov_err"
ok "--group-by provenance explicit owner + git buckets + no invent + no write"

[[ -f "$ROOT/.github/workflows/docs-audit.yml" ]] || fail "missing .github/workflows/docs-audit.yml"
grep -F -q "audit-claims.sh" "$ROOT/.github/workflows/docs-audit.yml" \
  || fail "docs-audit.yml must invoke audit-claims.sh"
if grep -E -q 'run:.*--(list-changed|list-claims|upsert-claims|record-haken|cascade-recommend|group-by)' "$ROOT/.github/workflows/docs-audit.yml"; then
  fail "docs-audit.yml must not invoke change-set helpers (CI gate is whole-matrix)"
fi
grep -E -q '\[x\].*\.github/workflows/docs-audit\.yml' "$ROOT/docs/plans/knowledge-os/README.md" \
  || fail "knowledge-os plan must mark the GitHub Actions example AC satisfied"
LC="$SKILL_DIR/references/living-claims.md"
[[ -f "$LC" ]] || fail "missing references/living-claims.md"
for anchor in "anchor.path" "severity" "critical" "Contradicted" "audit-claims" "Domain invariants" "no greenwash"; do
  grep -F -qi -- "$anchor" "$LC" || fail "living-claims.md missing: $anchor"
done
grep -F -q "Living claims" "$SKILL_FILE" || fail "SKILL.md missing Living claims"
grep -F -q "Living claims" "$MODES" || fail "modes.md missing Living claims"
grep -F -q "Narrative comments" "$MODES" || fail "modes.md missing Narrative comments"
grep -F -q "fact-vs-changed-symbol" "$MODES" || fail "modes.md missing fact-vs-changed-symbol"
grep -F -q "auto-delete" "$MODES" || fail "modes.md missing auto-delete non-goal"
grep -F -q "docs-universe" "$MODES" || fail "modes.md missing docs-universe escape"
grep -F -q "Valid-but-huge" "$MODES" || fail "modes.md missing Valid-but-huge escape"
grep -F -q "remeasure" "$MODES" || fail "modes.md missing anti-snapshot remeasure"
grep -F -q "Severity" "$SKILL_DIR/references/audit-template.md" \
  || fail "audit-template missing Severity"
ok "living-claims CI audit script + fixtures + GHA + skill anchors"

bash "$ROOT/scripts/test-ci-surface.sh" || fail "test-ci-surface.sh failed"
grep -F -q "ci-surface.sh" "$ROOT/install.sh" || fail "install.sh must ship ci-surface.sh"
grep -F -q "vercel-ci.md" "$SKILL_DIR/references/living-claims.md" \
  || fail "living-claims.md must name the Vercel recipe"
grep -F -q "Structural claims audit" "$ROOT/.github/workflows/docs-audit.yml" \
  || fail "docs-audit.yml job name drifted from the ci-surface matcher"
ok "ci-surface detect/read + no-Actions Vercel build e2e"

# ─── Go/no-go Gate A/B trail (v2.5.4) ────────────────────────────────────────
GN="$SKILL_DIR/references/go-nogo-template.md"
[[ -f "$GN" ]] || fail "missing references/go-nogo-template.md"
for anchor in \
  "Gate A" \
  "Gate B" \
  "N/A justificado" \
  "residual-risk" \
  "cannot be Go" \
  "living-claims CI" \
  "docs/ops/go-nogo.md" \
  "human captain" \
  "Never invent a Sí"
do
  grep -F -q -- "$anchor" "$GN" || fail "go-nogo-template.md missing: $anchor"
done
grep -F -q "Go/no-go" "$MODES" || fail "modes.md missing Go/no-go"
grep -F -q "cannot be Go" "$MODES" || fail "modes.md missing cannot be Go"
grep -F -q "living-claims CI" "$MODES" || fail "modes.md missing living-claims CI dual-plane"
grep -F -q "Go/no-go" "$SKILL_FILE" || fail "SKILL.md missing Go/no-go"
grep -F -q "docs/ops/go-nogo.md" "$SKILL_FILE" || fail "SKILL.md missing docs/ops/go-nogo.md"
grep -F -q "Go/no-go" "$SKILL_DIR/references/quality-checklist.md" \
  || fail "quality-checklist missing Go/no-go"
grep -F -q "Go/no-go" "$SKILL_DIR/references/audit-template.md" \
  || fail "audit-template missing Go/no-go token"
grep -F -q "docs/ops/go-nogo.md" "$SKILL_DIR/references/agents-md-template.md" \
  || fail "agents-md-template missing docs/ops/go-nogo.md"
ok "go/no-go Gate A/B trail anchors (template + modes + SKILL + QC + audit token)"

# ─── Prototype → production Appendix A honesty map (v2.5.5) ────────────────
P2P="$SKILL_DIR/references/prototype-to-production.md"
[[ -f "$P2P" ]] || fail "missing references/prototype-to-production.md"
for anchor in \
  "This page is the SSOT" \
  "generates" \
  "audits" \
  "out-of-scope (captain)" \
  "Problem / scope / non-goals" \
  "Domain invariants" \
  "Context diagram" \
  "Data inventory" \
  "Threat model 1-pager" \
  "ADRs" \
  "Definition of Done" \
  "Runbooks SEV" \
  "Gate A/B signed" \
  "Never claim we **generate**"
do
  grep -F -q -- "$anchor" "$P2P" || fail "prototype-to-production.md missing: $anchor"
done
# Honest today: do not claim generate for audit/out rows
for row in "Data inventory | **audits**" "Threat model 1-pager | **out-of-scope (captain)**" \
  "Runbooks SEV | **out-of-scope (captain)**" "Gate A/B signed | **out-of-scope (captain)**"
do
  grep -F -q -- "$row" "$P2P" || fail "prototype-to-production.md missing honest row: $row"
done
grep -F -q "prototype-to-production.md" "$SKILL_FILE" || fail "SKILL.md missing prototype-to-production pointer"
grep -F -q "Prototype → production coverage" "$MODES" || fail "modes.md missing §15 Prototype → production"
grep -F -q "## 14. Go/no-go decision trail" "$MODES" || fail "modes.md must keep §14 as go/no-go"
grep -F -q "## 15. Prototype → production coverage" "$MODES" || fail "modes.md missing §15 Appendix A (must not steal §14)"
grep -F -q "out-of-scope (captain)" "$SKILL_FILE" || fail "SKILL.md missing out-of-scope (captain)"
grep -F -q "Prototype → production" "$SKILL_DIR/references/quality-checklist.md" \
  || fail "quality-checklist missing Prototype → production"
grep -F -q "prototype-to-production.md" "$DISC" \
  || fail "skill-discovery missing prototype-to-production pointer"
ok "Appendix A honesty map (SSOT + pointers; generate≠audit; §14 go/no-go kept)"

# ─── §2 Mínimo product-domain pack (v2.5.6 · modes §16) ──────────────────────
QC="$SKILL_DIR/references/quality-checklist.md"
for anchor in \
  "§2 Mínimo" \
  "JTBD" \
  "killer assumptions" \
  "Missing stays Missing" \
  "alta" \
  "baja/export"
do
  grep -F -q -- "$anchor" "$MODES" || fail "modes.md missing §2 Mínimo anchor: $anchor"
  grep -F -q -- "$anchor" "$QC" || fail "quality-checklist missing §2 Mínimo anchor: $anchor"
done
grep -F -q "§2 Mínimo" "$SKILL_FILE" || fail "SKILL.md missing §2 Mínimo"
grep -F -q "Never invent product facts" "$SKILL_FILE" || fail "SKILL.md missing Never invent product facts"
grep -F -q "Never invent product facts" "$MODES" || fail "modes.md missing Never invent product facts"
grep -F -q "never invent product facts" "$QC" || fail "quality-checklist missing never invent product facts"
grep -F -q "## 16. Product domain Mínimo" "$MODES" || fail "modes.md missing §16 Product domain Mínimo heading"
grep -F -q "## 14. Go/no-go decision trail" "$MODES" || fail "modes.md must keep §14 Go/no-go"
grep -F -q "## 15. Prototype → production coverage" "$MODES" || fail "modes.md must keep §15 Appendix A (must not steal §14 or §15)"
ok "§2 Mínimo pack anchors (modes §16 + SKILL + QC; §14 go/no-go + §15 Appendix A intact)"

# ─── Production-harden DoD (v2.5.8 · modes §17 · §2 / §20) ───────────────────
for anchor in \
  "Production-harden DoD" \
  "production-harden" \
  "no volver a prototipo" \
  "no greenwash OK"
do
  grep -F -q -- "$anchor" "$MODES" || fail "modes.md missing production-harden DoD anchor: $anchor"
  grep -F -q -- "$anchor" "$QC" || fail "quality-checklist missing production-harden DoD anchor: $anchor"
done
grep -F -q "Production-harden DoD" "$SKILL_FILE" || fail "SKILL.md missing Production-harden DoD"
grep -F -q "Intent=\`production-harden\`" "$SKILL_FILE" || fail "SKILL.md missing Intent=production-harden"
grep -F -q "## 17. Production-harden DoD" "$MODES" || fail "modes.md missing §17 Production-harden DoD heading"
grep -F -q "## 14. Go/no-go decision trail" "$MODES" || fail "modes.md must keep §14 Go/no-go (production-harden must not steal it)"
grep -F -q "## 15. Prototype → production coverage" "$MODES" || fail "modes.md must keep §15 Appendix A"
grep -F -q "## 16. Product domain Mínimo" "$MODES" || fail "modes.md must keep §16 §2 Mínimo"
grep -F -q "Production-harden DoD" "$P2P" || fail "prototype-to-production.md missing Production-harden DoD on Definition of Done row"
ok "production-harden DoD anchors (modes §17 + SKILL + QC; §14/§15/§16 intact)"

# ─── Sólido states/transitions (v2.5.9 · modes §18 · Pedro norte §2) ─────────
for anchor in \
  "Sólido states/transitions" \
  "no flag soup" \
  "never invent domain states" \
  "Missing stays Missing"
do
  grep -F -q -- "$anchor" "$MODES" || fail "modes.md missing Sólido states/transitions anchor: $anchor"
  grep -F -q -- "$anchor" "$QC" || fail "quality-checklist missing Sólido states/transitions anchor: $anchor"
done
grep -F -q "Sólido states/transitions" "$SKILL_FILE" || fail "SKILL.md missing Sólido states/transitions"
grep -F -q "Never invent domain states" "$SKILL_FILE" || fail "SKILL.md missing Never invent domain states"
grep -F -q "## 18. Sólido states/transitions" "$MODES" || fail "modes.md missing §18 Sólido states/transitions heading"
grep -F -q "## 14. Go/no-go decision trail" "$MODES" || fail "modes.md must keep §14 Go/no-go (states/transitions must not steal it)"
grep -F -q "## 15. Prototype → production coverage" "$MODES" || fail "modes.md must keep §15 Appendix A"
grep -F -q "## 16. Product domain Mínimo" "$MODES" || fail "modes.md must keep §16 §2 Mínimo"
grep -F -q "## 17. Production-harden DoD" "$MODES" || fail "modes.md must keep §17 production-harden DoD"
ok "Sólido states/transitions anchors (modes §18 + SKILL + QC; §14/§15/§16/§17 intact)"

# ─── Cold-agent readable (v2.5.10 · modes §19) ───────────────────────────────
for anchor in \
  "Cold-agent readable" \
  "as we discussed" \
  "invent product intent" \
  "Missing stays Missing"
do
  grep -F -q -- "$anchor" "$MODES" || fail "modes.md missing Cold-agent readable anchor: $anchor"
  grep -F -q -- "$anchor" "$QC" || fail "quality-checklist missing Cold-agent readable anchor: $anchor"
done
grep -F -q "Cold-agent readable" "$SKILL_FILE" || fail "SKILL.md missing Cold-agent readable"
grep -F -q "Never invent product intent" "$SKILL_FILE" || fail "SKILL.md missing Never invent product intent"
grep -F -q "## 19. Cold-agent readable" "$MODES" || fail "modes.md missing §19 Cold-agent readable heading"
grep -F -q "## 14. Go/no-go decision trail" "$MODES" || fail "modes.md must keep §14 Go/no-go (cold-agent must not steal it)"
grep -F -q "## 15. Prototype → production coverage" "$MODES" || fail "modes.md must keep §15 Appendix A"
grep -F -q "## 16. Product domain Mínimo" "$MODES" || fail "modes.md must keep §16 §2 Mínimo"
grep -F -q "## 17. Production-harden DoD" "$MODES" || fail "modes.md must keep §17 production-harden DoD"
grep -F -q "## 18. Sólido states/transitions" "$MODES" || fail "modes.md must keep §18 Sólido states/transitions"
grep -F -q "Next actions" "$SKILL_DIR/references/plan-template.md" || fail "plan-template missing Next actions"
grep -F -q "Cold-agent readable" "$SKILL_DIR/references/plan-template.md" || fail "plan-template missing Cold-agent readable"
grep -F -q "Cold-agent readable" "$SKILL_DIR/references/implementation-bridge.md" || fail "implementation-bridge missing Cold-agent readable on promote"
ok "Cold-agent readable anchors (modes §19 + SKILL + QC + templates; §14–§18 intact)"

# ─── Plans layout (v2.5.11 · modes §20) ──────────────────────────────────────
for anchor in \
  "Plans layout" \
  "docs/plans/<github-login>" \
  "_archive" \
  "gh api user -q .login" \
  "archive-on-finish" \
  "never invent"
do
  grep -F -q -- "$anchor" "$MODES" || fail "modes.md missing Plans layout anchor: $anchor"
done
for anchor in \
  "Plans layout" \
  "docs/plans/<github-login>" \
  "_archive" \
  "archive-on-finish" \
  "never invent"
do
  grep -F -q -- "$anchor" "$QC" || fail "quality-checklist missing Plans layout anchor: $anchor"
done
grep -F -q "Plans layout" "$SKILL_FILE" || fail "SKILL.md missing Plans layout"
grep -F -q "docs/plans/<github-login>" "$SKILL_FILE" || fail "SKILL.md missing docs/plans/<github-login>"
grep -F -q "_archive" "$SKILL_FILE" || fail "SKILL.md missing _archive"
grep -F -q "never invent" "$SKILL_FILE" || fail "SKILL.md missing never invent (Plans layout)"
grep -F -q "## 20. Plans layout" "$MODES" || fail "modes.md missing §20 Plans layout heading"
grep -F -q "## 14. Go/no-go decision trail" "$MODES" || fail "modes.md must keep §14 Go/no-go (plans layout must not steal it)"
grep -F -q "## 15. Prototype → production coverage" "$MODES" || fail "modes.md must keep §15 Appendix A"
grep -F -q "## 16. Product domain Mínimo" "$MODES" || fail "modes.md must keep §16 §2 Mínimo"
grep -F -q "## 17. Production-harden DoD" "$MODES" || fail "modes.md must keep §17 production-harden DoD"
grep -F -q "## 18. Sólido states/transitions" "$MODES" || fail "modes.md must keep §18 Sólido states/transitions"
grep -F -q "## 19. Cold-agent readable" "$MODES" || fail "modes.md must keep §19 Cold-agent readable"
grep -F -q "docs/plans/<github-login>" "$SKILL_DIR/references/plan-template.md" || fail "plan-template missing docs/plans/<github-login>"
grep -F -q "_archive" "$SKILL_DIR/references/plan-template.md" || fail "plan-template missing _archive"
DESC_START=$(awk 'BEGIN{n=0} /^---$/{n++; next} n==1{print} n==2{exit}' "$SKILL_FILE" | awk '
  /^description:/{
    sub(/^description:[[:space:]]*/, "")
    if ($0 == ">" || $0 == "|" || $0 == ">-" || $0 == "|-") { grab=1; next }
    print $0
    grab=1
    next
  }
  grab && /^[a-zA-Z0-9_-]+:/ { exit }
  grab { print }
' | tr '\n' ' ' | sed 's/  */ /g;s/^ *//;s/ *$//')
echo "$DESC_START" | grep -q "^v${VER} —" || fail "SKILL.md description must start with v${VER} —"
ok "Plans layout anchors (modes §20 + SKILL + QC + templates; §14–§19 intact)"

# ─── Provenance grouping (v2.5.12 · modes §6.11) ─────────────────────────────
for anchor in \
  "--group-by provenance" \
  "bot/agent" \
  "never invent owner" \
  "propose-owner-or-archive" \
  "Provenance grouping"
do
  grep -F -q -- "$anchor" "$MODES" || fail "modes.md missing Provenance grouping anchor: $anchor"
done
for anchor in \
  "Provenance grouping" \
  "--group-by provenance" \
  "bot/agent" \
  "never invent"
do
  grep -F -q -- "$anchor" "$QC" || fail "quality-checklist missing Provenance grouping anchor: $anchor"
done
grep -F -q "Provenance grouping" "$SKILL_FILE" || fail "SKILL.md missing Provenance grouping"
grep -F -q -- "--group-by provenance" "$SKILL_FILE" || fail "SKILL.md missing --group-by provenance"
grep -F -q "## 6.11 Provenance grouping" "$MODES" || fail "modes.md missing §6.11 Provenance grouping heading"
grep -F -q "## 6.8 Reconcile classification" "$MODES" || fail "modes.md must keep §6.8 (provenance must not steal reconcile)"
grep -F -q "## 20. Plans layout" "$MODES" || fail "modes.md must keep §20 Plans layout"
grep -F -q -- "--group-by provenance" "$LC" || fail "living-claims.md missing --group-by provenance"
echo "$DESC_START" | grep -q "^v${VER} —" || fail "SKILL.md description must start with v${VER} —"
ok "Provenance grouping anchors (modes §6.11 + SKILL + QC + CLI; §6.8 and §14–§20 intact)"

# ─── Vibe-proof-auditor bridge (v2.5.15 · modes §21) ─────────────────────────
for anchor in \
  "Vibe-proof-auditor bridge" \
  "vibe-proof HITL propose" \
  "strong living architecture" \
  "no executable contract" \
  "no silent auto-run"
do
  grep -F -q -- "$anchor" "$MODES" || fail "modes.md missing Vibe-proof-auditor bridge anchor: $anchor"
  grep -F -q -- "$anchor" "$QC" || fail "quality-checklist missing Vibe-proof-auditor bridge anchor: $anchor"
done
grep -F -q "Vibe-proof-auditor bridge" "$SKILL_FILE" || fail "SKILL.md missing Vibe-proof-auditor bridge"
grep -F -q "vibe-proof HITL" "$SKILL_FILE" || fail "SKILL.md missing vibe-proof HITL"
grep -F -q "## 21. Vibe-proof-auditor bridge" "$MODES" || fail "modes.md missing §21 Vibe-proof-auditor bridge heading"
grep -F -q "## 9. ArkGate bridge" "$MODES" || fail "modes.md must keep §9 ArkGate (vibe-proof must not steal it)"
grep -F -q "## 20. Plans layout" "$MODES" || fail "modes.md must keep §20 Plans layout"
VPB="$SKILL_DIR/references/vibe-proof-bridge.md"
[[ -f "$VPB" ]] || fail "missing references/vibe-proof-bridge.md"
grep -F -q "not a second SSOT" "$VPB" || fail "vibe-proof-bridge.md missing not a second SSOT"
echo "$DESC_START" | grep -q "^v${VER} —" || fail "SKILL.md description must start with v${VER} —"
ok "Vibe-proof-auditor bridge anchors (modes §21 + SKILL + QC + reference; §9 and §14–§20 intact)"

# ─── Pstack plan bridge (v2.5.19 · modes §22) ────────────────────────────────
for anchor in \
  "Pstack plan bridge" \
  "pstack HITL propose" \
  "subtract-before-add" \
  "skip:absent" \
  "no silent auto-run"
do
  grep -F -q -- "$anchor" "$MODES" || fail "modes.md missing Pstack plan bridge anchor: $anchor"
  grep -F -q -- "$anchor" "$QC" || fail "quality-checklist missing Pstack plan bridge anchor: $anchor"
done
grep -F -q "Pstack plan bridge" "$SKILL_FILE" || fail "SKILL.md missing Pstack plan bridge"
grep -F -q "pstack HITL" "$SKILL_FILE" || fail "SKILL.md missing pstack HITL"
grep -F -q "## 22. Pstack plan bridge" "$MODES" || fail "modes.md missing §22 Pstack plan bridge heading"
grep -F -q "## 21. Vibe-proof-auditor bridge" "$MODES" || fail "modes.md must keep §21 vibe-proof (pstack must not steal it)"
grep -F -q "## 9. ArkGate bridge" "$MODES" || fail "modes.md must keep §9 ArkGate (pstack must not steal it)"
grep -F -q "## 20. Plans layout" "$MODES" || fail "modes.md must keep §20 Plans layout"
PSB="$SKILL_DIR/references/pstack-bridge.md"
[[ -f "$PSB" ]] || fail "missing references/pstack-bridge.md"
grep -F -q "not a second SSOT" "$PSB" || fail "pstack-bridge.md missing not a second SSOT"
grep -F -q "with checkpoint" "$PSB" || fail "pstack-bridge.md missing with checkpoint"
echo "$DESC_START" | grep -q "^v${VER} —" || fail "SKILL.md description must start with v${VER} —"
ok "Pstack plan bridge anchors (modes §22 + SKILL + QC + reference; §9, §20, §21 intact)"

if [[ "$FAILS" -gt 0 ]]; then
  echo ""
  echo "❌ Hardening failed: $FAILS issue(s)"
  exit 1
fi

echo ""
echo "✅ Skill hardening tests passed"
