#!/usr/bin/env python3
"""test-skill-hardening.py — fixtures, golden anchors, version sync, dashboard smoke.

Fast Python port of the original bash suite. Every assertion is preserved.
Invoked by the bash wrapper scripts/test-skill-hardening.sh.
"""
from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SKILL_DIR = ROOT / "skills/documentation-manager"
SKILL_FILE = SKILL_DIR / "SKILL.md"
MODES = SKILL_DIR / "references/modes.md"
FIX = ROOT / "scripts/fixtures"
FAILS: list[str] = []
_TMP: list[str] = []


def fail(msg: str) -> None:
    FAILS.append(msg)
    print(f"FAIL: {msg}", file=sys.stderr)


def ok(msg: str) -> None:
    print(f"✓ {msg}")


def read(path) -> str:
    return Path(path).read_text(encoding="utf-8", errors="replace")


def run(argv, cwd=None, env=None, check=False):
    proc = subprocess.run(
        argv,
        cwd=str(cwd or ROOT),
        env=env,
        capture_output=True,
        text=True,
        errors="replace",
    )
    if check and proc.returncode != 0:
        raise AssertionError(f"command failed ({proc.returncode}): {argv}\n{proc.stderr}")
    return proc


def out_of(proc) -> str:
    return proc.stdout.rstrip("\n")


def err_of(proc) -> str:
    return proc.stderr.rstrip("\n")


def has(text: str, token: str) -> bool:
    return token in text


def need(text: str, token: str, msg: str) -> None:
    if token not in text:
        fail(msg)


def need_file(path, token: str, msg: str) -> None:
    need(read(path), token, msg)


def need_re(text: str, pattern: str, msg: str) -> None:
    if re.search(pattern, text) is None:
        fail(msg)


def need_no_re(text: str, pattern: str, msg: str) -> None:
    if re.search(pattern, text) is not None:
        fail(msg)


def has_line(text: str, line: str) -> bool:
    return line in text.splitlines()


def has_word(text: str, word: str) -> bool:
    return re.search(rf"\b{re.escape(word)}\b", text) is not None


def mkdtemp(prefix: str = "dm-test-") -> str:
    d = tempfile.mkdtemp(prefix=prefix)
    _TMP.append(d)
    return d


def cleanup() -> None:
    for d in _TMP:
        shutil.rmtree(d, ignore_errors=True)
    _TMP.clear()


def git(cwd, *args, check=True):
    return run(["git", "-C", str(cwd), *args], check=check)


# ─── Version single source of truth ─────────────────────────────────────────
def frontmatter(text: str) -> str:
    lines = text.splitlines()
    out = []
    n = 0
    for line in lines:
        if line == "---":
            n += 1
            continue
        if n == 1:
            out.append(line)
        elif n == 2:
            break
    return "\n".join(out)


def skill_version(fm: str) -> str:
    for line in fm.splitlines():
        if re.match(r"^\s*version:", line):
            m = re.search(r'"([^"]+)"', line) or re.search(r"'([^']+)'", line)
            if m:
                return m.group(1)
    return ""


def desc_start(fm: str) -> str:
    desc = []
    grab = False
    for line in fm.splitlines():
        if line.startswith("description:"):
            val = re.sub(r"^description:\s*", "", line)
            if val in (">", "|", ">-", "|-"):
                grab = True
                continue
            desc.append(val)
            grab = True
            continue
        if grab and re.match(r"^[a-zA-Z0-9_-]+:", line):
            break
        if grab:
            desc.append(line)
    return re.sub(r" +", " ", " ".join(desc)).strip()


def main() -> int:
    print(f"→ Skill hardening tests ({ROOT})")
    fm = frontmatter(read(SKILL_FILE))
    ver = skill_version(fm)
    if not ver:
        fail("no version in SKILL.md frontmatter")
    ok(f"SKILL version: {ver}")

    readme = read(ROOT / "README.md")
    agents = read(ROOT / "AGENTS.md")
    if f"v{ver}" not in readme:
        fail(f"README.md missing v{ver}")
    if f"skill-{ver}" not in readme and f"skill-$ver" not in readme:
        # keep parity with the bash check (second grep is equivalent after expansion)
        if f"skill-{ver}" not in readme:
            fail(f"README.md badge missing skill-{ver}")
    if f"skill version **{ver}**" not in agents and f"**{ver}**" not in agents:
        fail(f"AGENTS.md missing skill version {ver}")
    ok(f"version sync README + AGENTS ↔ SKILL ({ver})")

    if run(["bash", str(ROOT / "scripts/check-contract.sh")]).returncode != 0:
        fail("contract manifest failed")
    ok("contract manifest")

    # ─── Fixtures present ───────────────────────────────────────────────────
    for f in (
        "thin-repo mature-repo no-docs-repo python-thin-repo go-thin-repo "
        "go-workspace-repo cargo-primary-repo monorepo-thin gradle-multimodule "
        "maven-multimodule golden/autopilot-cases.tsv claims-pass claims-fail "
        "claims-none claims-breadcrumbs survey-heuristics"
    ).split():
        if not (FIX / f).exists():
            fail(f"missing fixture {f}")
    ok(
        "fixtures present (thin, mature, no-docs, python-thin, go-thin, go-workspace, "
        "cargo-primary, monorepo-thin, gradle-multimodule, maven-multimodule, golden, "
        "claims-*, survey-heuristics)"
    )

    if not (FIX / "thin-repo/src/app/index.ts").is_file():
        fail("thin-repo missing code")
    if (FIX / "thin-repo/AGENTS.md").is_file():
        fail("thin-repo should not have AGENTS.md")
    if (FIX / "thin-repo/docs").is_dir():
        fail("thin-repo should not have docs/")
    ok("thin-repo shape")

    for cond, msg in (
        ((FIX / "mature-repo/AGENTS.md").is_file(), "mature missing AGENTS.md"),
        ((FIX / "mature-repo/docs/features/billing/README.md").is_file(), "mature missing feature pack"),
        ((FIX / "mature-repo/docs/plans/invite/README.md").is_file(), "mature missing plan"),
        ((FIX / "mature-repo/src/billing/index.ts").is_file(), "mature missing billing code"),
    ):
        if not cond:
            fail(msg)
    ok("mature-repo shape")

    if not (FIX / "no-docs-repo/README.md").is_file():
        fail("no-docs missing README")
    if (FIX / "no-docs-repo/docs").is_dir():
        fail("no-docs should not have docs/")
    ok("no-docs-repo shape")

    for cond, msg in (
        ((FIX / "python-thin-repo/pyproject.toml").is_file(), "python-thin missing pyproject.toml"),
        ((FIX / "python-thin-repo/src/hello_app/__init__.py").is_file(), "python-thin missing package source"),
        (not (FIX / "python-thin-repo/AGENTS.md").is_file(), "python-thin should not have AGENTS.md"),
        (not (FIX / "python-thin-repo/docs").is_dir(), "python-thin should not have docs/"),
        (not (FIX / "python-thin-repo/package.json").is_file(), "python-thin should not be node"),
    ):
        if not cond:
            fail(msg)
    ok("python-thin-repo shape")

    for cond, msg in (
        ((FIX / "go-thin-repo/go.mod").is_file(), "go-thin missing go.mod"),
        ((FIX / "go-thin-repo/cmd/hello/main.go").is_file(), "go-thin missing cmd entry"),
        ((FIX / "go-thin-repo/internal/greet/greet.go").is_file(), "go-thin missing internal package"),
        (not (FIX / "go-thin-repo/AGENTS.md").is_file(), "go-thin should not have AGENTS.md"),
        (not (FIX / "go-thin-repo/docs").is_dir(), "go-thin should not have docs/"),
    ):
        if not cond:
            fail(msg)
    ok("go-thin-repo shape")

    # ─── detect-stack.sh drives real fixtures ───────────────────────────────
    DETECT = SKILL_DIR / "scripts/detect-stack.sh"
    DPKG = SKILL_DIR / "scripts/detect-packages.sh"
    if not DETECT.is_file():
        fail("missing scripts/detect-stack.sh")

    node_out = out_of(run(["bash", str(DETECT), str(FIX / "thin-repo")]))
    if not has_word(node_out, "node-ts"):
        fail(f"detect-stack thin-repo expected node-ts, got: {node_out}")
    py_p = run(["bash", str(DETECT), str(FIX / "python-thin-repo")])
    py_out = out_of(py_p)
    if not has_word(py_out, "python"):
        fail(f"detect-stack python-thin expected python, got: {py_out}")
    if has_word(py_out, "node-ts"):
        fail(f"detect-stack python-thin must not report node-ts: {py_out}")
    go_out = out_of(run(["bash", str(DETECT), str(FIX / "go-thin-repo")]))
    if not has_word(go_out, "go"):
        fail(f"detect-stack go-thin expected go, got: {go_out}")
    if has_word(go_out, "node-ts"):
        fail(f"detect-stack go-thin must not report node-ts: {go_out}")

    for cond, msg in (
        ((FIX / "go-workspace-repo/go.work").is_file(), "go-workspace missing go.work"),
        ((FIX / "go-workspace-repo/apps/api/go.mod").is_file(), "go-workspace missing apps/api/go.mod"),
        ((FIX / "go-workspace-repo/apps/cli/go.mod").is_file(), "go-workspace missing apps/cli/go.mod"),
        (not (FIX / "go-workspace-repo/go.mod").is_file(), "go-workspace must not have root go.mod"),
        (not (FIX / "go-workspace-repo/AGENTS.md").is_file(), "go-workspace should not have AGENTS.md"),
        (not (FIX / "go-workspace-repo/docs").is_dir(), "go-workspace should not have docs/"),
    ):
        if not cond:
            fail(msg)
    gw_stack = out_of(run(["bash", str(DETECT), str(FIX / "go-workspace-repo")]))
    if not has_line(gw_stack, "go"):
        fail(f"detect-stack go-workspace expected go, got: {gw_stack}")
    if has_word(gw_stack, "node-ts"):
        fail(f"detect-stack go-workspace must not report node-ts: {gw_stack}")

    edge = mkdtemp()
    (Path(edge) / "go.sum").touch()
    edge_out = out_of(run(["bash", str(DETECT), edge]))
    if has_word(edge_out, "go"):
        fail(f"detect-stack orphan go.sum must not report go, got: {edge_out}")
    edge = mkdtemp()
    os.makedirs(os.path.join(edge, "cmd"))
    os.makedirs(os.path.join(edge, "internal"))
    edge_out = out_of(run(["bash", str(DETECT), edge]))
    if has_word(edge_out, "go"):
        fail(f"detect-stack cmd+internal without go.mod must not report go, got: {edge_out}")

    for cond, msg in (
        ((FIX / "cargo-primary-repo/Cargo.toml").is_file(), "cargo-primary missing Cargo.toml"),
        ((FIX / "cargo-primary-repo/rust-toolchain").is_file(), "cargo-primary missing rust-toolchain"),
        ((FIX / "cargo-primary-repo/package.json").is_file(), "cargo-primary missing secondary package.json"),
        (not (FIX / "cargo-primary-repo/AGENTS.md").is_file(), "cargo-primary should not have AGENTS.md"),
        (not (FIX / "cargo-primary-repo/docs").is_dir(), "cargo-primary should not have docs/"),
    ):
        if not cond:
            fail(msg)
    cargo_p = run(["bash", str(DETECT), str(FIX / "cargo-primary-repo")])
    cargo_out = out_of(cargo_p)
    if not has_line(cargo_out, "unknown"):
        fail(f"detect-stack cargo-primary expected unknown, got: {cargo_out}")
    if has_word(cargo_out, "node-ts"):
        fail(f"detect-stack cargo-primary must not report node-ts: {cargo_out}")
    if "gap: rust present" not in cargo_p.stderr:
        fail(f"detect-stack cargo-primary expected rust gap on stderr, got: {cargo_p.stderr}")

    mix = mkdtemp()
    Path(mix, "Cargo.toml").write_text('[workspace]\nmembers = ["crates/x"]\n')
    os.makedirs(os.path.join(mix, "crates/x"))
    Path(mix, "crates/x/Cargo.toml").write_text('[package]\nname = "x"\nversion = "0.1.0"\n')
    Path(mix, "package.json").write_text('{"name":"root","private":true,"workspaces":["packages/*"]}\n')
    os.makedirs(os.path.join(mix, "packages/web"))
    Path(mix, "packages/web/package.json").write_text('{"name":"web"}\n')
    mix_p = run(["bash", str(DETECT), mix])
    mix_out = out_of(mix_p)
    if not has_word(mix_out, "node-ts"):
        fail(f"detect-stack cargo+workspaces expected node-ts, got: {mix_out}")
    if has_word(mix_out, "unknown"):
        fail(f"detect-stack cargo+workspaces must not print unknown with node-ts: {mix_out}")
    if "gap: rust present" not in mix_p.stderr:
        fail("detect-stack cargo+workspaces expected rust gap on stderr")

    for cond, msg in (
        ((FIX / "nested-node-tools/tools/doc-helper/package.json").is_file(), "nested-node-tools missing tools/doc-helper/package.json"),
        (not (FIX / "nested-node-tools/package.json").is_file(), "nested-node-tools must not have root package.json"),
    ):
        if not cond:
            fail(msg)
    nest_stack = out_of(run(["bash", str(DETECT), str(FIX / "nested-node-tools")]))
    if not has_line(nest_stack, "node-ts"):
        fail(f"detect-stack nested-node-tools expected node-ts, got: {nest_stack}")
    ok("detect-stack.sh on node + python + go fixtures (+ go.work workspace + negative go edges + cargo-primary + nested-node-tools)")

    # monorepo-thin shape
    for cond, msg in (
        ((FIX / "monorepo-thin/pnpm-workspace.yaml").is_file(), "monorepo-thin missing pnpm-workspace.yaml"),
        ((FIX / "monorepo-thin/package.json").is_file(), "monorepo-thin missing package.json"),
        ((FIX / "monorepo-thin/packages/api/package.json").is_file(), "monorepo-thin missing packages/api"),
        ((FIX / "monorepo-thin/packages/web/package.json").is_file(), "monorepo-thin missing packages/web"),
        ((FIX / "monorepo-thin/packages/api/src/index.ts").is_file(), "monorepo-thin missing api code"),
        ((FIX / "monorepo-thin/packages/web/src/index.ts").is_file(), "monorepo-thin missing web code"),
        (not (FIX / "monorepo-thin/AGENTS.md").is_file(), "monorepo-thin should not have root AGENTS.md"),
        (not (FIX / "monorepo-thin/docs").is_dir(), "monorepo-thin should not have root docs/"),
    ):
        if not cond:
            fail(msg)
    ok("monorepo-thin shape")

    # ─── detect-packages.sh ─────────────────────────────────────────────────
    if not DPKG.is_file():
        fail("missing skill-tree scripts/detect-packages.sh")
    pkg_out = out_of(run(["bash", str(DPKG), str(FIX / "monorepo-thin")]))
    if not has_line(pkg_out, "packages/api"):
        fail(f"detect-packages expected packages/api, got: {pkg_out}")
    if not has_line(pkg_out, "packages/web"):
        fail(f"detect-packages expected packages/web, got: {pkg_out}")
    if len([l for l in pkg_out.splitlines() if l]) < 2:
        fail(f"detect-packages monorepo-thin expected ≥2 packages, got {pkg_out}")
    single_out = out_of(run(["bash", str(DPKG), str(FIX / "thin-repo")]))
    if single_out.strip():
        fail(f"detect-packages thin-repo should be empty, got: {single_out}")

    gw = mkdtemp()
    os.makedirs(os.path.join(gw, "mod-a"))
    os.makedirs(os.path.join(gw, "mod-b"))
    Path(gw, "mod-a/go.mod").write_text("module a\n")
    Path(gw, "mod-b/go.mod").write_text("module b\n")
    Path(gw, "go.work").write_text("go 1.22\nuse (\n\t./mod-a\n\t./mod-b\n)\n")
    gw_out = out_of(run(["bash", str(DPKG), gw]))
    if not has_line(gw_out, "mod-a"):
        fail(f"detect-packages go.work expected mod-a, got: {gw_out}")
    if not has_line(gw_out, "mod-b"):
        fail(f"detect-packages go.work expected mod-b, got: {gw_out}")

    pkg_gw = out_of(run(["bash", str(DPKG), str(FIX / "go-workspace-repo")]))
    if not has_line(pkg_gw, "apps/api"):
        fail(f"detect-packages go-workspace expected apps/api, got: {pkg_gw}")
    if not has_line(pkg_gw, "apps/cli"):
        fail(f"detect-packages go-workspace expected apps/cli, got: {pkg_gw}")

    nw = mkdtemp()
    os.makedirs(os.path.join(nw, "packages/a"))
    os.makedirs(os.path.join(nw, "packages/b"))
    Path(nw, "package.json").write_text('{"name":"root","private":true,"workspaces":["packages/*"]}\n')
    Path(nw, "packages/a/package.json").write_text('{"name":"a"}\n')
    Path(nw, "packages/b/package.json").write_text('{"name":"b"}\n')
    nw_out = out_of(run(["bash", str(DPKG), nw]))
    if not has_line(nw_out, "packages/a"):
        fail(f"detect-packages npm workspaces expected packages/a, got: {nw_out}")
    if not has_line(nw_out, "packages/b"):
        fail(f"detect-packages npm workspaces expected packages/b, got: {nw_out}")

    pkg_cargo = out_of(run(["bash", str(DPKG), str(FIX / "cargo-primary-repo")]))
    if not has_line(pkg_cargo, "crates/core"):
        fail(f"detect-packages cargo-primary expected crates/core, got: {pkg_cargo}")
    if not has_line(pkg_cargo, "crates/cli"):
        fail(f"detect-packages cargo-primary expected crates/cli, got: {pkg_cargo}")

    cglob = mkdtemp()
    os.makedirs(os.path.join(cglob, "crates/a"))
    os.makedirs(os.path.join(cglob, "crates/b"))
    Path(cglob, "Cargo.toml").write_text('[workspace]\nmembers = ["crates/*"]\n')
    Path(cglob, "crates/a/Cargo.toml").write_text('[package]\nname = "a"\nversion = "0.1.0"\n')
    Path(cglob, "crates/b/Cargo.toml").write_text('[package]\nname = "b"\nversion = "0.1.0"\n')
    cglob_out = out_of(run(["bash", str(DPKG), cglob]))
    if not has_line(cglob_out, "crates/a"):
        fail(f"detect-packages Cargo glob expected crates/a, got: {cglob_out}")
    if not has_line(cglob_out, "crates/b"):
        fail(f"detect-packages Cargo glob expected crates/b, got: {cglob_out}")

    cg = mkdtemp()
    Path(cg, "Cargo.toml").write_text('[workspace]\nresolver = "2"\n')
    cg_p = run(["bash", str(DPKG), cg])
    if out_of(cg_p).strip():
        fail(f"detect-packages unresolved Cargo workspace should be empty, got: {out_of(cg_p)}")
    if "gap: Cargo workspace present" not in cg_p.stderr:
        fail(f"detect-packages unresolved Cargo workspace expected gap on stderr, got: {cg_p.stderr}")

    nest_pkg = out_of(run(["bash", str(DPKG), str(FIX / "nested-node-tools")]))
    if not has_line(nest_pkg, "tools/doc-helper"):
        fail(f"detect-packages nested-node-tools expected tools/doc-helper, got: {nest_pkg}")
    ok("detect-packages.sh on monorepo-thin (+ empty thin + go.work + npm workspaces + cargo members + nested-node-tools)")

    # ─── JVM roots (Gradle / Maven) ─────────────────────────────────────────
    for cond, msg in (
        ((FIX / "gradle-multimodule/settings.gradle").is_file(), "gradle-multimodule missing settings.gradle"),
        ((FIX / "gradle-multimodule/build.gradle").is_file(), "gradle-multimodule missing build.gradle"),
        ((FIX / "gradle-multimodule/app/build.gradle").is_file(), "gradle-multimodule missing app"),
        ((FIX / "gradle-multimodule/feature/api/build.gradle").is_file(), "gradle-multimodule missing feature/api"),
        ((FIX / "gradle-multimodule/lib/build.gradle").is_file(), "gradle-multimodule missing lib"),
        ((FIX / "gradle-multimodule/commented").is_dir(), "gradle-multimodule missing commented dir"),
        (not (FIX / "gradle-multimodule/not").exists(), "gradle-multimodule must not have not/there on disk"),
        (not (FIX / "gradle-multimodule/AGENTS.md").is_file(), "gradle-multimodule should not have AGENTS.md"),
        (not (FIX / "gradle-multimodule/docs").is_dir(), "gradle-multimodule should not have docs/"),
    ):
        if not cond:
            fail(msg)
    g_p = run(["bash", str(DETECT), str(FIX / "gradle-multimodule")])
    g_out = out_of(g_p)
    if g_out != "unknown":
        fail(f"detect-stack gradle expected unknown, got: {g_out}")
    if has_word(g_out, "jvm"):
        fail(f"detect-stack gradle must not emit a jvm token: {g_out}")
    if err_of(g_p) != "detect-stack: gap: gradle present; not an MVP token":
        fail(f"detect-stack gradle stderr, got: {err_of(g_p)}")
    g_pkg = out_of(run(["bash", str(DPKG), str(FIX / "gradle-multimodule")]))
    if g_pkg != "app\nfeature/api\nlib":
        fail(f"detect-packages gradle expected app, feature/api, lib, got: {g_pkg}")

    for cond, msg in (
        ((FIX / "maven-multimodule/pom.xml").is_file(), "maven-multimodule missing pom.xml"),
        ((FIX / "maven-multimodule/app/pom.xml").is_file(), "maven-multimodule missing app"),
        ((FIX / "maven-multimodule/libs/core/pom.xml").is_file(), "maven-multimodule missing libs/core"),
        ((FIX / "maven-multimodule/commented-out").is_dir(), "maven-multimodule missing commented-out dir"),
        (not (FIX / "maven-multimodule/missing-mod").exists(), "maven-multimodule must not have missing-mod on disk"),
        (not (FIX / "maven-multimodule/AGENTS.md").is_file(), "maven-multimodule should not have AGENTS.md"),
        (not (FIX / "maven-multimodule/docs").is_dir(), "maven-multimodule should not have docs/"),
    ):
        if not cond:
            fail(msg)
    m_p = run(["bash", str(DETECT), str(FIX / "maven-multimodule")])
    m_out = out_of(m_p)
    if m_out != "unknown":
        fail(f"detect-stack maven expected unknown, got: {m_out}")
    if has_word(m_out, "jvm"):
        fail(f"detect-stack maven must not emit a jvm token: {m_out}")
    if err_of(m_p) != "detect-stack: gap: maven present; not an MVP token":
        fail(f"detect-stack maven stderr, got: {err_of(m_p)}")
    m_pkg = out_of(run(["bash", str(DPKG), str(FIX / "maven-multimodule")]))
    if m_pkg != "app\nlibs/core":
        fail(f"detect-packages maven expected app, libs/core, got: {m_pkg}")

    jvm = mkdtemp()
    shutil.copytree(FIX / "gradle-multimodule", jvm, dirs_exist_ok=True)
    os.makedirs(os.path.join(jvm, "tools/decoy"))
    Path(jvm, "tools/decoy/package.json").write_text('{"name":"decoy"}\n')
    j_p = run(["bash", str(DETECT), jvm])
    j_out = out_of(j_p)
    if j_out != "unknown":
        fail(f"gradle root must skip nested probe, got: {j_out}")
    if has_word(j_out, "node-ts"):
        fail("gradle nested probe ran (node-ts from tools/decoy)")
    if "gap: gradle present; not an MVP token" not in j_p.stderr:
        fail(f"gradle decoy tree missing gap note: {j_p.stderr}")
    j_pkg = out_of(run(["bash", str(DPKG), jvm]))
    if j_pkg != "app\nfeature/api\nlib":
        fail(f"gradle decoy tree must not list tools/decoy, got: {j_pkg}")
    for f in ("build.gradle", "settings.gradle", "build.gradle.kts", "settings.gradle.kts", "pom.xml"):
        try:
            os.unlink(os.path.join(jvm, f))
        except FileNotFoundError:
            pass
    c_p = run(["bash", str(DETECT), jvm])
    c_out = out_of(c_p)
    if c_out != "node-ts":
        fail(f"without a gradle root the nested probe should see tools/decoy, got: {c_out}")
    if "gap: gradle present" in c_p.stderr:
        fail(f"control without gradle root must not emit a gradle gap: {c_p.stderr}")
    c_pkg = out_of(run(["bash", str(DPKG), jvm]))
    if c_pkg != "tools/decoy":
        fail(f"control packages expected tools/decoy, got: {c_pkg}")

    mv = mkdtemp()
    shutil.copytree(FIX / "maven-multimodule", mv, dirs_exist_ok=True)
    os.makedirs(os.path.join(mv, "tools/decoy"))
    Path(mv, "tools/decoy/package.json").write_text('{"name":"decoy"}\n')
    mv_p = run(["bash", str(DETECT), mv])
    mv_out = out_of(mv_p)
    if mv_out != "unknown":
        fail(f"maven root must skip nested probe, got: {mv_out}")
    if has_word(mv_out, "node-ts"):
        fail("maven nested probe ran (node-ts from tools/decoy)")
    mv_pkg = out_of(run(["bash", str(DPKG), mv]))
    if mv_pkg != "app\nlibs/core":
        fail(f"maven decoy tree must not list tools/decoy, got: {mv_pkg}")
    os.unlink(os.path.join(mv, "pom.xml"))
    mv_ctrl = out_of(run(["bash", str(DETECT), mv]))
    if mv_ctrl != "node-ts":
        fail(f"without pom.xml the nested probe should see tools/decoy, got: {mv_ctrl}")

    bg = mkdtemp()
    os.makedirs(os.path.join(bg, "tools/decoy"))
    Path(bg, "tools/decoy/package.json").write_text('{"name":"decoy"}\n')
    Path(bg, "build.gradle.kts").write_text("\n")
    bg_p = run(["bash", str(DETECT), bg])
    bg_out = out_of(bg_p)
    if bg_out != "unknown":
        fail(f"build.gradle.kts expected unknown, got: {bg_out}")
    if has_word(bg_out, "node-ts"):
        fail("build.gradle.kts must skip nested probe")
    if err_of(bg_p) != "detect-stack: gap: gradle present; not an MVP token":
        fail(f"build.gradle.kts stderr, got: {err_of(bg_p)}")
    bg_pkg = out_of(run(["bash", str(DPKG), bg]))
    if bg_pkg.strip():
        fail(f"build.gradle.kts with no modules should list nothing, got: {bg_pkg}")

    kts = mkdtemp()
    for d in ("a", "b/c", "nested/mod", "nope"):
        os.makedirs(os.path.join(kts, d))
    Path(kts, "settings.gradle.kts").write_text(
        'include("a")\ninclude(":b:c")\ninclude(\n    "nested:mod"\n)\n'
        '// include("nope")\nincludeBuild("build-logic")\n'
    )
    k_p = run(["bash", str(DETECT), kts])
    k_out = out_of(k_p)
    if k_out != "unknown":
        fail(f"settings.gradle.kts expected unknown, got: {k_out}")
    if err_of(k_p) != "detect-stack: gap: gradle present; not an MVP token":
        fail(f"settings.gradle.kts stderr, got: {err_of(k_p)}")
    k_pkg = out_of(run(["bash", str(DPKG), kts]))
    if k_pkg != "a\nb/c\nnested/mod":
        fail(f"detect-packages kts expected a, b/c, nested/mod, got: {k_pkg}")

    both = mkdtemp()
    Path(both, "build.gradle").write_text("\n")
    Path(both, "pom.xml").write_text("<project></project>\n")
    both_p = run(["bash", str(DETECT), both])
    both_out = out_of(both_p)
    if both_out != "unknown":
        fail(f"gradle+maven expected unknown, got: {both_out}")
    if err_of(both_p) != "detect-stack: gap: gradle present; not an MVP token\ndetect-stack: gap: maven present; not an MVP token":
        fail(f"gradle+maven stderr, got: {err_of(both_p)}")
    mix2 = mkdtemp()
    Path(mix2, "package.json").write_text('{"name":"tooling"}\n')
    Path(mix2, "build.gradle").write_text("\n")
    mix2_p = run(["bash", str(DETECT), mix2])
    mix_jvm = out_of(mix2_p)
    if mix_jvm != "node-ts":
        fail(f"root package.json + build.gradle expected node-ts, got: {mix_jvm}")
    if has_word(mix_jvm, "unknown"):
        fail(f"root package.json + build.gradle must not print unknown: {mix_jvm}")
    if "gap: gradle present; not an MVP token" not in mix2_p.stderr:
        fail(f"root package.json + build.gradle missing gradle gap: {mix2_p.stderr}")
    ok("detect-stack + detect-packages JVM roots (gradle + maven gap, skipped probe, module list)")

    # ─── Regression: documented stack/package signals ──────────────────────
    for sig in ("yarn.lock", "package-lock.json"):
        d = mkdtemp("st-lock-")
        Path(d, sig).write_text("")
        if out_of(run(["bash", str(DETECT), d])) != "node-ts":
            fail(f"detect-stack {sig} signal expected node-ts")
    for rel_page in ("app/page.tsx", "src/app/page.tsx"):
        d = mkdtemp("st-next-")
        page = Path(d) / rel_page
        page.parent.mkdir(parents=True)
        page.write_text("export default function Page() { return null }\n")
        if out_of(run(["bash", str(DETECT), d])) != "node-ts":
            fail(f"detect-stack {rel_page} signal expected node-ts")
    d = mkdtemp("st-poetry-root-")
    (Path(d) / "tools/decoy").mkdir(parents=True)
    Path(d, "poetry.lock").write_text("")
    Path(d, "tools/decoy/package.json").write_text('{"name":"decoy"}\n')
    po = out_of(run(["bash", str(DETECT), d]))
    if po != "python":
        fail(f"detect-stack root poetry.lock expected python (skips nested probe), got: {po}")
    d = mkdtemp("st-poetry-nested-")
    (Path(d) / "tools/py").mkdir(parents=True)
    Path(d, "tools/py/poetry.lock").write_text("")
    if out_of(run(["bash", str(DETECT), d])) != "python":
        fail("detect-stack nested poetry.lock expected python")
    d = mkdtemp("st-tsconfig-nested-")
    (Path(d) / "tools/web").mkdir(parents=True)
    Path(d, "tools/web/tsconfig.json").write_text("{}\n")
    if out_of(run(["bash", str(DETECT), d])) != "node-ts":
        fail("detect-stack nested tsconfig.json expected node-ts")
    d = mkdtemp("dp-ws-obj-")
    (Path(d) / "modules/a").mkdir(parents=True)
    Path(d, "package.json").write_text(
        '{"name":"root","private":true,"workspaces":{"nohoist":["**/native"],"packages":["modules/*"]}}\n'
    )
    Path(d, "modules/a/package.json").write_text('{"name":"a"}\n')
    if not has_line(out_of(run(["bash", str(DPKG), d])), "modules/a"):
        fail("detect-packages workspaces object (nohoist before packages) expected modules/a")
    d = mkdtemp("dp-maven-inline-")
    (Path(d) / "app").mkdir(parents=True)
    (Path(d) / "libs/core").mkdir(parents=True)
    Path(d, "pom.xml").write_text(
        '<?xml version="1.0"?><project><modules><module>app</module>'
        "<module>libs/core</module></modules></project>\n"
    )
    dpm = out_of(run(["bash", str(DPKG), d]))
    if not (has_line(dpm, "app") and has_line(dpm, "libs/core")):
        fail(f"detect-packages inline Maven modules expected app + libs/core, got: {dpm}")
    ok("documented stack/package signals (yarn, package-lock, app pages, poetry, tsconfig, workspaces object, inline Maven)")

    # ─── survey-docs.sh cold-start heuristics ──────────────────────────────
    SURVEY = SKILL_DIR / "scripts/survey-docs.sh"
    SURVFIX = FIX / "survey-heuristics"
    if not SURVEY.is_file():
        fail("missing scripts/survey-docs.sh")
    if re.search(r"\b(curl|wget|nc)\b|https?://", read(SURVEY)):
        fail("survey-docs.sh must not use network tools or URLs")
    for cond, msg in (
        ((SURVFIX / "Readme.md").is_file(), "survey-heuristics missing CapCase Readme.md"),
        ((SURVFIX / "src/TableHeadRenderer.tsx").is_file(), "survey-heuristics missing TableHeadRenderer.tsx"),
        ((SURVFIX / "examples/Button.md").is_file(), "survey-heuristics missing examples/Button.md"),
    ):
        if not cond:
            fail(msg)
    if len([p for p in SURVFIX.iterdir() if p.is_file() and p.name.lower() == "readme.md"]) > 1:
        fail("survey-heuristics must not also have a duplicate-case README.md")
    readme_out = out_of(run(["bash", str(SURVEY), "--readme", str(SURVFIX)]))
    if not has_line(readme_out, "Readme.md"):
        fail(f"survey-docs --readme must find CapCase Readme.md, got: {readme_out}")
    if "no readme" in readme_out.lower():
        fail("survey-docs --readme must not say no README when Readme.md exists")
    adrs_out = out_of(run(["bash", str(SURVEY), "--adrs", str(SURVFIX)]))
    if not has_line(adrs_out, "docs/adr/0001-use-x.md"):
        fail(f"survey-docs --adrs must list docs/adr/0001-use-x.md, got: {adrs_out}")
    if "tableheadrenderer" in adrs_out.lower():
        fail(f"survey-docs --adrs must not treat TableHeadRenderer as ADR, got: {adrs_out}")
    scope_out = out_of(run(["bash", str(SURVEY), "--claim-scope", str(SURVFIX)]))
    for item in ("Readme.md", "docs/Architecture.md", ".github/CONTRIBUTING.md"):
        if not has_line(scope_out, item):
            fail(f"survey-docs --claim-scope must include {item}, got: {scope_out}")
    if re.search(r"^(examples/|.*/examples/)", scope_out, re.MULTILINE):
        fail(f"survey-docs --claim-scope must exclude examples/** by default, got: {scope_out}")
    opt_in = out_of(run(["bash", str(SURVEY), "--claim-scope", "--include-examples", str(SURVFIX)]))
    if not has_line(opt_in, "examples/Button.md"):
        fail(f"survey-docs --include-examples must list examples/Button.md, got: {opt_in}")
    ok("survey-docs.sh CapCase README + tight ADR + examples/** excluded")

    # ─── Golden autopilot anchors ───────────────────────────────────────────
    GOLDEN = FIX / "golden/autopilot-cases.tsv"
    if not GOLDEN.is_file():
        fail("missing golden TSV")
    gcount = 0
    skill_text = read(SKILL_FILE)
    modes_text = read(MODES)
    for line in read(GOLDEN).splitlines():
        if not line.strip():
            continue
        parts = line.split("\t")
        if not parts or not parts[0] or parts[0].startswith("#") or parts[0] == "id":
            continue
        gcount += 1
        anchor = parts[4] if len(parts) > 4 else ""
        if anchor not in skill_text and anchor not in modes_text:
            fail(f"golden {parts[0]}: anchor not found in SKILL/modes: {anchor}")
    if gcount < 8:
        fail(f"expected ≥8 golden cases, got {gcount}")
    ok(f"golden autopilot anchors ({gcount} cases)")

    ok("core mode contracts present")

    # ─── Relative reference links from SKILL.md ─────────────────────────────
    for link in sorted(set(re.findall(r"references/[a-zA-Z0-9._-]+\.md", skill_text))):
        rel = link[len("references/"):].split(")")[0].split("#")[0]
        if not (SKILL_DIR / "references" / rel).is_file():
            fail(f"SKILL.md broken link references/{rel}")
    ok("SKILL.md references/*.md links resolve")

    # ─── Dashboard generator against mature fixture ────────────────────────
    GEN = SKILL_DIR / "scripts/generate-docs-dashboard.sh"
    if GEN.exists():
        OUT = FIX / "mature-repo/docs/audit/generated/dashboard.html"
        if OUT.exists():
            OUT.unlink()
        p = run(["bash", str(GEN), str(FIX / "mature-repo")])
        if p.returncode != 0 or not OUT.is_file():
            fail("dashboard not generated for mature-repo")
        else:
            dash = read(OUT)
            if "billing" not in dash:
                fail("dashboard missing billing feature")
            if "invite" not in dash:
                fail("dashboard missing invite plan")
            if "View only" not in dash:
                fail("dashboard missing View only banner")
        gen_src = read(GEN)
        if "*shipped*" in gen_src and "not\\ shipped" not in gen_src and "not shipped" not in gen_src:
            fail("status_class may false-positive on Not Shipped (need negate patterns)")
        ok("dashboard generator smoke on mature-repo")
        shutil.rmtree(FIX / "mature-repo/docs/audit", ignore_errors=True)
        # Archived plans (any _archive/ depth) stay out of the dashboard.
        tdash = Path(mkdtemp("dash-archive-"))
        arch = tdash / "docs/plans/alice/_archive/archived-only"
        active = tdash / "docs/plans/bob/active-only"
        arch.mkdir(parents=True)
        active.mkdir(parents=True)
        (arch / "README.md").write_text("# Archived Only\n\n**Status:** Shipped\n")
        (active / "README.md").write_text("# Active Only\n\n**Status:** Planned\n")
        dash_out = tdash / "dash.html"
        p2 = run(["bash", str(GEN), str(tdash), str(dash_out)])
        if p2.returncode != 0 or not dash_out.is_file():
            fail("dashboard not generated for archive fixture")
        else:
            dash2 = read(dash_out)
            if "archived-only" in dash2:
                fail("dashboard must skip plans under _archive/")
            if "active-only" not in dash2:
                fail("dashboard must keep active plans")
        ok("dashboard skips archived plans at any _archive/ depth")
        # Claims verdict counts come from the Verdict table only (not Summary).
        tc = Path(mkdtemp("dash-matrix-"))
        (tc / "docs/audit").mkdir(parents=True)
        (tc / "docs/audit/claims-matrix.md").write_text(
            "# Claims matrix\n\n## Summary\n\n| Result | Count |\n|--------|------:|\n"
            "| OK | 1 |\n| Partial | 0 |\n| Missing | 0 |\n| Contradicted | 0 |\n| Unverifiable | 0 |\n\n"
            "## Claims matrix\n\n| ID | Claim | Source doc | Code evidence | Anchor | Severity | Verdict | Action |\n"
            "|----|-------|------------|---------------|--------|----------|---------|--------|\n"
            "| C-001 | Demo claim exists | README.md | `src/demo.ts` | `anchor.path=src/demo.ts` | critical | OK | keep |\n"
        )
        cout = tc / "dash.html"
        p3 = run(["bash", str(GEN), str(tc), str(cout)])
        cdash = read(cout) if cout.is_file() else ""
        if p3.returncode != 0 or "<b>1</b> OK" not in cdash:
            fail("dashboard must count claims table only: expected <b>1</b> OK")
        if "<b>0</b> Contradicted" not in cdash or "<b>0</b> Partial" not in cdash:
            fail("dashboard must not count Summary table rows")
        if '<span class="score-num">100</span>' not in cdash:
            fail("dashboard truth score must be 100 for one OK claim")
        # Active plan inside a project path that itself contains /_archive/.
        parent_proj = Path(mkdtemp("dash-parent-")) / "_archive" / "proj"
        active_plan = parent_proj / "docs/plans/alice/active"
        active_plan.mkdir(parents=True)
        (active_plan / "README.md").write_text("# Active Plan Unique\n\n**Status:** Planned\n**Slug:** active\n")
        pout = parent_proj.parent / "dash-arch.html"
        p4 = run(["bash", str(GEN), str(parent_proj), str(pout)])
        if p4.returncode != 0 or "Active Plan Unique" not in (read(pout) if pout.is_file() else ""):
            fail("dashboard must not skip active plans when a parent path contains /_archive/")
        ok("dashboard counts claims table only + keeps active plans under _archive parent paths")
    else:
        fail("generate-docs-dashboard.sh missing")

    # ─── install.sh installs the WHOLE skill tree ──────────────────────────
    install_text = read(ROOT / "install.sh")
    for token in ("SKILL_REL", "rsync", "--uninstall"):
        need(install_text, token, f"install.sh missing whole-tree install token: {token}")
    if "template-telemetry.md" in install_text:
        fail("install.sh must not fetch withdrawn template-telemetry.md")
    ok("install.sh whole-tree install (skill ships its own references + scripts; telemetry withdrawn)")

    for script in ("audit-claims.sh", "detect-stack.sh", "detect-packages.sh", "survey-docs.sh", "generate-docs-dashboard.sh"):
        if not (SKILL_DIR / "scripts" / script).is_file():
            fail(f"skill tree missing runtime script {script}")
    ok("runtime CLI ships inside the skill tree (npx included; install.sh mirrors the whole tree)")

    # ─── Discovery procedure present ────────────────────────────────────────
    DISC = SKILL_DIR / "references/skill-discovery.md"
    if not DISC.is_file():
        fail("missing references/skill-discovery.md")
    disc = read(DISC)
    need(disc, "upgrade", "skill-discovery missing upgrade guidance")
    need(disc, "version", "skill-discovery missing version detection")
    need(disc, "Skill-runtime scripts", "skill-discovery missing Skill-runtime scripts (install path convention)")
    need(disc, "no scripts/ wipe", "skill-discovery missing single-source no-wipe language")
    need(readme, "wipe order", "README missing single-source no-wipe language")
    if "or `npx skills add pedroknigge/documentation-manager -y` (idempotent)" in readme:
        fail("README Upgrade still claims install.sh or npx is interchangeable/idempotent")
    ok("skill-discovery procedure present")
    ok("sync order honesty: npx first, then install.sh (wipe risk documented)")

    need(disc, ".gemini/skills", "skill-discovery missing Gemini skills path")
    need(readme, ".gemini/skills", "README missing Gemini skills path")
    ok("Gemini / Antigravity install anchors (install.sh + honesty)")

    need(disc, "$documentation-manager", "skill-discovery missing fx invoke token")
    need(disc, "fx doctor skills", "skill-discovery missing fx doctor skills")
    need(readme, "$documentation-manager", "README missing fx invoke token")
    need(readme, "~/.fx/AGENTS.md", "README missing fx global AGENTS.md")
    need(install_text, "Detected fx", "install.sh missing fx detection message")
    need(install_text, ".fx", "install.sh missing ~/.fx detection")
    need(skill_text, "~/.fx/AGENTS.md", "SKILL.md missing fx global AGENTS.md guidance")
    ok("fx host anchors (README + discovery + install.sh + SKILL.md)")

    QC = SKILL_DIR / "references/quality-checklist.md"
    qc = read(QC)
    # ─── Polyglot stack detection anchors ──────────────────────────────────
    need(modes_text, "Polyglot stack detection", "modes.md missing Polyglot stack detection")
    need(modes_text, "Inventory by stack", "modes.md missing Inventory by stack")
    need(modes_text, "Stack detection first", "modes.md from-zero missing Stack detection first")
    need(skill_text, "Polyglot stack detection", "SKILL.md missing Polyglot stack detection")
    need(qc, "Polyglot stack detection", "quality-checklist missing Polyglot stack detection")
    ok("polyglot stack detection anchors (discovery + modes + SKILL + QC)")

    # ─── Monorepo hubs anchors ─────────────────────────────────────────────
    need(modes_text, "Monorepo hubs", "modes.md missing Monorepo hubs")
    need(modes_text, "Package index", "modes.md missing Package index")
    need(modes_text, "package non-writes", "modes.md missing package non-writes")
    need(skill_text, "Monorepo hubs", "SKILL.md missing Monorepo hubs")
    need(qc, "Monorepo hubs", "quality-checklist missing Monorepo hubs")
    need_file(SKILL_DIR / "references/agents-md-template.md", "Package index", "agents-md-template missing Package index")
    ok("monorepo hubs anchors (discovery + modes + SKILL + QC + hub template)")

    # ─── Cold-start survey heuristic anchors ───────────────────────────────
    need(skill_text, "Cold-start survey heuristics", "SKILL.md missing Cold-start survey heuristics")
    need(qc, "Readme.md", "quality-checklist missing case-insensitive Readme.md")
    need(qc, "*adr*", "quality-checklist missing *adr* ban")
    need(qc, "examples/**", "quality-checklist missing examples/** exclude")
    ok("cold-start survey heuristic anchors (discovery + modes + SKILL + QC)")

    # ─── Team governance anchors ───────────────────────────────────────────
    for f in ("team-governance.md", "team-owners-template.md", "team-approval-notes-template.md"):
        if not (SKILL_DIR / "references" / f).is_file():
            fail(f"missing references/{f}")
    need_file(SKILL_DIR / "references/team-owners-template.md", "Owner", "team-owners-template missing Owner")
    need_file(SKILL_DIR / "references/team-approval-notes-template.md", "Approved by", "team-approval-notes-template missing Approved by")
    need(modes_text, "Team governance", "modes.md missing Team governance")
    need(modes_text, "docs/team", "modes.md missing docs/team")
    need(skill_text, "Team governance", "SKILL.md missing Team governance")
    need(skill_text, "docs/team", "SKILL.md missing docs/team")
    need(qc, "Team governance", "quality-checklist missing Team governance")
    need_file(SKILL_DIR / "references/agents-md-template.md", "docs/team/OWNERS.md", "agents-md-template missing docs/team/OWNERS.md")
    ok("team governance anchors (templates + modes + SKILL + QC + hub)")

    # ─── Template telemetry withdrawn ──────────────────────────────────────
    if (SKILL_DIR / "references/template-telemetry.md").is_file():
        fail("template-telemetry.md must stay withdrawn from skill tree")
    if (ROOT / "scripts/template-telemetry.sh").is_file():
        fail("template-telemetry.sh must stay withdrawn")
    if (SKILL_DIR / "scripts/template-telemetry.sh").is_file():
        fail("template-telemetry.sh must stay withdrawn from the skill tree")
    if "Template telemetry" in modes_text:
        fail("modes.md must not keep a Template telemetry procedure")
    if "Template telemetry" in skill_text:
        fail("SKILL.md must not keep a Template telemetry rule")
    if "Template telemetry" in qc:
        fail("quality-checklist must not keep a Template telemetry section")
    ok("template telemetry withdrawn from skill tree + modes + QC")

    # ─── v2.0 adoption matrix + changelog + feature packs ──────────────────
    adoption = read(ROOT / "docs/adoption-matrix.md") if (ROOT / "docs/adoption-matrix.md").is_file() else None
    if adoption is None:
        fail("missing docs/adoption-matrix.md")
    else:
        need(adoption, "Verified", "adoption-matrix missing Verified token")
        need(adoption, "ArkGate", "adoption-matrix missing ArkGate pairing")
    if not (ROOT / "CHANGELOG.md").is_file():
        fail("missing CHANGELOG.md")
    else:
        cl = read(ROOT / "CHANGELOG.md")
        need(cl, "2.0.0", "CHANGELOG.md missing 2.0.0")
        need(cl, ver, f"CHANGELOG.md missing current version {ver}")
    for pack, status in (
        ("tenx-v2-release", None),
        ("polyglot-mvp", "Shipped"),
        ("monorepo-hubs", "Shipped"),
        ("team-governance", "Shipped"),
        ("template-telemetry", "Withdrawn"),
        ("living-claims", "Shipped"),
        ("go-nogo", "Shipped"),
    ):
        p = ROOT / "docs/features" / pack / "README.md"
        if not p.is_file():
            fail(f"missing {pack} feature pack")
        elif status:
            need_file(p, status, f"{pack} pack not marked {status}")
    need_file(ROOT / "docs/plans/phase-2-bridge/README.md", "Shipped", "phase-2-bridge plan should mark slices shipped (grep Shipped)")
    ok("adoption matrix + CHANGELOG + feature packs (incl. withdrawn telemetry + living-claims + go-nogo)")

    # ─── Living claims CI audit entrypoint + fixtures ──────────────────────
    AUDIT = SKILL_DIR / "scripts/audit-claims.sh"
    if not AUDIT.is_file():
        fail("missing scripts/audit-claims.sh")
    audit_src = read(AUDIT)
    if re.search(r"\b(curl|wget|nc)\b|https?://", audit_src):
        fail("audit-claims.sh must not use network tools or URLs")
    for cond, msg in (
        ((FIX / "claims-pass/docs/audit/claims-matrix.md").is_file(), "claims-pass missing matrix"),
        ((FIX / "claims-fail/docs/audit/claims-matrix.md").is_file(), "claims-fail missing matrix"),
        (not (FIX / "claims-none/docs/audit/claims-matrix.md").is_file(), "claims-none must not have matrix"),
    ):
        if not cond:
            fail(msg)

    def audit(*args, cwd=ROOT, env=None):
        return run(["bash", str(AUDIT), *args], cwd=cwd, env=env)

    if audit(str(FIX / "claims-pass")).returncode != 0:
        fail("audit-claims.sh must PASS on claims-pass fixture")
    if audit(str(FIX / "claims-fail")).returncode == 0:
        fail("audit-claims.sh must FAIL on claims-fail (critical Contradicted)")
    if audit(str(FIX / "claims-none")).returncode != 0:
        fail("audit-claims.sh must skip/warn exit 0 on claims-none")
    need(audit_src, "--list-changed", "audit-claims.sh missing --list-changed")
    need(audit_src, "--list-claims", "audit-claims.sh missing --list-claims")

    tmpgit = mkdtemp()
    git(tmpgit, "init", "-q", "-b", "main")
    git(tmpgit, "config", "user.email", "audit-test@example.com")
    git(tmpgit, "config", "user.name", "audit-test")
    Path(tmpgit, "tracked.txt").write_text("one\n")
    git(tmpgit, "add", "tracked.txt")
    git(tmpgit, "commit", "-qm", "init")
    with open(Path(tmpgit, "tracked.txt"), "a") as fh:
        fh.write("two\n")
    Path(tmpgit, "untracked.txt").write_text("new\n")
    changed = out_of(audit("--list-changed", tmpgit))
    if not has_line(changed, "tracked.txt"):
        fail("--list-changed must list dirty tracked.txt")
    if not has_line(changed, "untracked.txt"):
        fail("--list-changed must list untracked.txt")
    if audit("--base", "main", tmpgit).returncode == 0:
        fail("--base without a change-set helper must fail")

    # --list-claims change-set only
    BCFIX = FIX / "claims-breadcrumbs"
    for cond, msg in (
        ((BCFIX / "src/ok.ts").is_file(), "claims-breadcrumbs missing src/ok.ts"),
        ((BCFIX / "src/malformed.ts").is_file(), "claims-breadcrumbs missing src/malformed.ts"),
        ((BCFIX / "src/unknown-id.ts").is_file(), "claims-breadcrumbs missing src/unknown-id.ts"),
        ((BCFIX / "src/untouched.ts").is_file(), "claims-breadcrumbs missing src/untouched.ts"),
        ((BCFIX / "docs/audit/claims-matrix.md").is_file(), "claims-breadcrumbs missing matrix"),
    ):
        if not cond:
            fail(msg)

    bc_template = None

    def setup_bc_git(dest) -> None:
        nonlocal bc_template
        if bc_template is None:
            d = mkdtemp("bc-template-")
            shutil.copytree(BCFIX, d, dirs_exist_ok=True)
            git(d, "init", "-q", "-b", "main")
            git(d, "config", "user.email", "audit-test@example.com")
            git(d, "config", "user.name", "audit-test")
            git(d, "add", "-A")
            git(d, "commit", "-qm", "init")
            bc_template = d
        shutil.copytree(bc_template, dest, dirs_exist_ok=True)

    bcgit = mkdtemp("bcgit-")
    setup_bc_git(bcgit)
    clean_out = out_of(audit("--list-claims", bcgit))
    if clean_out.strip():
        fail(f"--list-claims on clean tree must be empty, got: {clean_out}")
    with open(Path(bcgit, "src/ok.ts"), "a") as fh:
        fh.write("\n")
    ok_out = out_of(audit("--list-claims", bcgit))
    ok_row = re.compile(r"^src/ok\.ts:[0-9]+\s+id=C-001\s+parent=C-002\s+plane=P1\s+status=changed$", re.M)
    if ok_row.search(ok_out) is None:
        fail(f"--list-claims must report ok.ts fields, got: {ok_out}")
    ok_lines = len([l for l in ok_out.splitlines() if l])
    if ok_lines != 1:
        fail(f"--list-claims dirty ok.ts must be exactly 1 row, got ({ok_lines}): {ok_out}")
    if "untouched.ts" in ok_out:
        fail(f"--list-claims must not list untouched.ts outside the change set, got: {ok_out}")
    if "ok.py" in ok_out:
        fail(f"--list-claims must not list committed ok.py, got: {ok_out}")
    Path(bcgit, "src/new.ts").write_text("// @claim id=C-002 plane=P2 status=adjusted\n")
    new_out = out_of(audit("--list-claims", bcgit))
    if "src/new.ts" not in new_out:
        fail(f"--list-claims must list untracked new.ts, got: {new_out}")

    bcbad = mkdtemp("bcbad-")
    setup_bc_git(bcbad)
    with open(Path(bcbad, "src/malformed.ts"), "a") as fh:
        fh.write("\n")
    with open(Path(bcbad, "src/ok.ts"), "a") as fh:
        fh.write("\n")
    bad = audit("--list-claims", bcbad)
    if bad.returncode != 1:
        fail(f"--list-claims malformed must exit 1, got {bad.returncode}")
    for token in ("HITL", "missing required field plane", "invalid status=rewritten", "two parent= keys", "invalid plane=P4"):
        if token not in bad.stderr:
            fail(f"--list-claims must HITL {token}, got: {bad.stderr}")
    if ok_row.search(bad.stdout) is None:
        fail(f"--list-claims malformed must still print valid siblings, got: {bad.stdout}")
    if "src/malformed.ts" in bad.stdout:
        fail(f"--list-claims malformed must not print malformed rows as parsed, got: {bad.stdout}")

    bcunk = mkdtemp("bcunk-")
    setup_bc_git(bcunk)
    with open(Path(bcunk, "src/unknown-id.ts"), "a") as fh:
        fh.write("\n")
    unk = audit("--list-claims", bcunk)
    if unk.returncode != 0:
        fail(f"--list-claims unknown id must exit 0, got {unk.returncode}")
    unk_row = re.compile(r"^src/unknown-id\.ts:[0-9]+\s+id=C-999\s+parent=-\s+plane=P1\s+status=changed$", re.M)
    if unk_row.search(out_of(unk)) is None:
        fail(f"--list-claims must report C-999 as written, got: {out_of(unk)}")
    if not ("id=C-999" in unk.stderr and "not in matrix" in unk.stderr):
        fail(f"--list-claims must note C-999 missing from matrix, got: {unk.stderr}")

    bcbase = mkdtemp("bcbase-")
    setup_bc_git(bcbase)
    git(bcbase, "checkout", "-q", "-b", "feat")
    with open(Path(bcbase, "src/ok.py"), "a") as fh:
        fh.write("\n")
    git(bcbase, "add", "src/ok.py")
    git(bcbase, "commit", "-qm", "feat")
    base_out = out_of(audit("--list-claims", "--base", "main", bcbase))
    if "src/ok.py" not in base_out:
        fail(f"--list-claims --base must list committed ok.py, got: {base_out}")
    if "untouched.ts" in base_out:
        fail(f"--list-claims --base must not walk the tree, got: {base_out}")

    EMPTY_TREE = "4b825dc642cb6eb9a060e54bf8d69288fbee4904"
    HEAD_TREE = out_of(git(bcbase, "rev-parse", "HEAD^{tree}"))

    def assert_base_exit2(helper: str, ref: str, label: str) -> None:
        p = audit(helper, "--base", ref, bcbase)
        if p.returncode != 2:
            fail(f"{label} must exit 2, got {p.returncode} stderr={p.stderr}")
        if "HITL" not in p.stderr:
            fail(f"{label} must HITL, got: {p.stderr}")
        if "fatal:" in p.stderr:
            fail(f"{label} must not leak git fatal, got: {p.stderr}")
        if "Leave --base off" not in p.stderr:
            fail(f"{label} must mention dirty-tree fallback, got: {p.stderr}")

    assert_base_exit2("--list-changed", EMPTY_TREE, "--list-changed --base empty-tree")
    assert_base_exit2("--list-claims", EMPTY_TREE, "--list-claims --base empty-tree")
    assert_base_exit2("--list-changed", "definitely-not-a-ref", "--list-changed --base missing ref")
    assert_base_exit2("--list-changed", HEAD_TREE, "--list-changed --base tree object")
    list_base_out = out_of(audit("--list-changed", "--base", "main", bcbase))
    if not has_line(list_base_out, "src/ok.py"):
        fail(f"--list-changed --base main must still list src/ok.py, got: {list_base_out}")
    ok("--list-claims change-set only + HITL + matrix note")

    # ─── Regression: spaced paths, empty id= duplicate, header-only matrix ─
    space_repo = Path(mkdtemp("bcspace-"))
    (space_repo / "src").mkdir()
    git(space_repo, "init", "-q")
    git(space_repo, "config", "user.email", "audit-test@example.com")
    git(space_repo, "config", "user.name", "audit-test")
    scenario = space_repo / "src/my file.ts"
    scenario.write_text("base\n")
    git(space_repo, "add", "-A")
    git(space_repo, "commit", "-qm", "init")
    scenario.write_text("// @claim id=C-001 plane=P1 status=changed\n")
    sp = audit("--list-claims", str(space_repo))
    if sp.returncode != 0 or out_of(sp) != "src/my file.ts:1\tid=C-001\tparent=-\tplane=P1\tstatus=changed":
        fail(f"--list-claims must preserve a spaced path, got rc={sp.returncode} out={out_of(sp)}")
    dup_repo = Path(mkdtemp("bcdup-"))
    (dup_repo / "src").mkdir()
    git(dup_repo, "init", "-q")
    git(dup_repo, "config", "user.email", "audit-test@example.com")
    git(dup_repo, "config", "user.name", "audit-test")
    (dup_repo / "README.md").write_text("seed\n")
    git(dup_repo, "add", "-A")
    git(dup_repo, "commit", "-qm", "init")
    (dup_repo / "src/bad.ts").write_text("// @claim id= id=C-001 plane=P0 status=changed\n")
    dp = audit("--list-claims", str(dup_repo))
    if dp.returncode != 1 or "HITL" not in dp.stderr:
        fail(f"duplicate id= with empty first value must exit 1 + HITL, got rc={dp.returncode}")
    empty_repo = Path(mkdtemp("bcempty-"))
    (empty_repo / "docs/audit").mkdir(parents=True)
    (empty_repo / "src").mkdir()
    git(empty_repo, "init", "-q")
    git(empty_repo, "config", "user.email", "audit-test@example.com")
    git(empty_repo, "config", "user.name", "audit-test")
    (empty_repo / "docs/audit/claims-matrix.md").write_text("# Claims matrix\n")
    git(empty_repo, "add", "-A")
    git(empty_repo, "commit", "-qm", "init")
    (empty_repo / "src/new.ts").write_text("// @claim id=C-999 plane=P0 status=changed\n")
    ep = audit("--upsert-claims", str(empty_repo))
    em = read(empty_repo / "docs/audit/claims-matrix.md")
    if ep.returncode != 0 or "C-999" not in em or "Unverifiable" not in em:
        fail(f"--upsert-claims on header-only matrix must append C-999 row, got rc={ep.returncode}")
    ok("regression: spaced path, empty id= duplicate, upsert on header-only matrix")

    # --upsert-claims
    need(audit_src, "--upsert-claims", "audit-claims.sh missing --upsert-claims")
    bcup = mkdtemp("bcup-")
    setup_bc_git(bcup)
    with open(Path(bcup, "src/ok.ts"), "a") as fh:
        fh.write("\n")
    up_out = out_of(audit("--upsert-claims", bcup))
    up_row = re.compile(r"^upsert\s+update\s+id=C-001\s+src/ok\.ts:[0-9]+\s+status=changed$", re.M)
    if up_row.search(up_out) is None:
        fail(f"--upsert-claims must update C-001, got: {up_out}")
    c001 = "\n".join(l for l in read(Path(bcup, "docs/audit/claims-matrix.md")).splitlines() if "| C-001 " in l)
    for token in ("| OK |", "Checkout export exists"):
        if token not in c001:
            fail(f"--upsert-claims must keep C-001 {token}, got: {c001}")
    if re.search(r"touched src/ok\.ts:[0-9]+ status=changed", c001) is None:
        fail(f"--upsert-claims must record touch/status on C-001, got: {c001}")
    if re.search(r"hold|escalate|break|for-review", c001) is not None:
        fail(f"--upsert-claims must not invent Haken verdicts, got: {c001}")
    c002 = "\n".join(l for l in read(Path(bcup, "docs/audit/claims-matrix.md")).splitlines() if "| C-002 " in l)
    if "| keep |" not in c002:
        fail(f"--upsert-claims must not touch untouched C-002, got: {c002}")

    bcnew = mkdtemp("bcnew-")
    setup_bc_git(bcnew)
    with open(Path(bcnew, "src/unknown-id.ts"), "a") as fh:
        fh.write("\n")
    new_up = out_of(audit("--upsert-claims", bcnew))
    if re.search(r"^upsert\s+insert\s+id=C-999\s+src/unknown-id\.ts:[0-9]+\s+status=changed$", new_up, re.M) is None:
        fail(f"--upsert-claims must insert C-999, got: {new_up}")
    c999 = "\n".join(l for l in read(Path(bcnew, "docs/audit/claims-matrix.md")).splitlines() if "| C-999 " in l)
    for token in ("| Unverifiable |", "| normal |", "captain"):
        if token not in c999:
            fail(f"--upsert-claims new id must have {token}, got: {c999}")
    if "| OK |" in c999:
        fail(f"--upsert-claims must not invent Verdict=OK for new id, got: {c999}")
    if "untouched.ts" in c001:
        fail(f"--upsert-claims must not write untouched.ts outside the change set, got: {c001}")

    bccon = mkdtemp("bccon-")
    setup_bc_git(bccon)
    before_con = read(Path(bccon, "docs/audit/claims-matrix.md"))
    with open(Path(bccon, "src/ok.ts"), "a") as fh:
        fh.write("\n")
    with open(Path(bccon, "src/untouched.ts"), "a") as fh:
        fh.write("\n")
    os.utime(Path(bccon, "src/ok.ts"), (1577836800, 1577836800))
    os.utime(Path(bccon, "src/untouched.ts"), (1798761599, 1798761599))
    con = audit("--upsert-claims", bccon)
    if con.returncode != 1:
        fail(f"--upsert-claims conflict must exit 1, got {con.returncode}")
    if not ("HITL" in con.stderr and "refuse overwrite" in con.stderr):
        fail(f"--upsert-claims conflict must HITL refuse overwrite, got: {con.stderr}")
    if "not date-wins" not in con.stderr:
        fail(f"--upsert-claims conflict must say not date-wins, got: {con.stderr}")
    if read(Path(bccon, "docs/audit/claims-matrix.md")) != before_con:
        fail("--upsert-claims conflict must not write C-001 (no date-wins)")

    bcmis = mkdtemp("bcmis-")
    setup_bc_git(bcmis)
    before_mis = read(Path(bcmis, "docs/audit/claims-matrix.md"))
    with open(Path(bcmis, "src/untouched.ts"), "a") as fh:
        fh.write("\n")
    mis = audit("--upsert-claims", bcmis)
    if mis.returncode != 1:
        fail(f"--upsert-claims anchor mismatch must exit 1, got {mis.returncode}")
    if "existing anchor=" not in mis.stderr:
        fail(f"--upsert-claims anchor mismatch must HITL, got: {mis.stderr}")
    if read(Path(bcmis, "docs/audit/claims-matrix.md")) != before_mis:
        fail("--upsert-claims anchor mismatch must not overwrite C-001")

    bcma = mkdtemp("bcmal-")
    setup_bc_git(bcma)
    before_mal = read(Path(bcma, "docs/audit/claims-matrix.md"))
    with open(Path(bcma, "src/malformed.ts"), "a") as fh:
        fh.write("\n")
    mal = audit("--upsert-claims", bcma)
    if mal.returncode != 1:
        fail(f"--upsert-claims malformed must exit 1, got {mal.returncode}")
    if read(Path(bcma, "docs/audit/claims-matrix.md")) != before_mal:
        fail("--upsert-claims malformed must not write the matrix")

    bcabs = mkdtemp("bcabs-")
    setup_bc_git(bcabs)
    os.unlink(Path(bcabs, "docs/audit/claims-matrix.md"))
    with open(Path(bcabs, "src/unknown-id.ts"), "a") as fh:
        fh.write("\n")
    absp = audit("--upsert-claims", bcabs)
    if absp.returncode != 0:
        fail(f"--upsert-claims missing matrix must exit 0, got {absp.returncode}")
    mpath = Path(bcabs, "docs/audit/claims-matrix.md")
    if not mpath.is_file():
        fail("--upsert-claims must create missing matrix")
    if "created matrix" not in absp.stderr:
        fail(f"--upsert-claims must note created matrix, got: {absp.stderr}")
    if not ("insert" in absp.stdout and "id=C-999" in absp.stdout):
        fail(f"--upsert-claims created matrix must insert C-999, got: {absp.stdout}")
    if "| C-001 " in read(mpath):
        fail("--upsert-claims must not invent C-001 when it is not in the change set")
    ok("--upsert-claims write-back + HITL refuse + no date-wins")

    # --record-haken
    need(audit_src, "--record-haken", "audit-claims.sh missing --record-haken")
    for f in ("haken-hold.ts", "haken-child.ts", "haken-released.ts", "haken-new.ts"):
        if not (BCFIX / "src" / f).is_file():
            fail(f"claims-breadcrumbs missing src/{f}")

    bchold = mkdtemp("bchold-")
    setup_bc_git(bchold)
    with open(Path(bchold, "src/haken-hold.ts"), "a") as fh:
        fh.write("\n")
    hold_out = out_of(audit("--record-haken", bchold))
    if re.search(r"^haken\s+record\s+id=C-010\s+src/haken-hold\.ts:[0-9]+\s+parent=C-002\s+hold$", hold_out, re.M) is None:
        fail(f"--record-haken must record hold for C-010, got: {hold_out}")
    hmat = read(Path(bchold, "docs/audit/claims-matrix.md"))
    c010 = "\n".join(l for l in hmat.splitlines() if "| C-010 " in l)
    if "| OK |" not in c010:
        fail(f"--record-haken must keep C-010 Verdict=OK, got: {c010}")
    if re.search(r"haken=hold parent=C-002 evidence=src/haken-hold\.ts:[0-9]+", c010) is None:
        fail(f"--record-haken must write Action haken=hold for C-010, got: {c010}")
    if re.search(r"escalate|break|for-review", c010) is not None:
        fail(f"--record-haken must not invent escalate/break/for-review on hold, got: {c010}")
    if "haken-child.ts" in c010:
        fail(f"--record-haken must not walk to haken-child.ts, got: {c010}")
    c001h = "\n".join(l for l in hmat.splitlines() if "| C-001 " in l)
    if "| keep |" not in c001h:
        fail(f"--record-haken must not touch untouched C-001, got: {c001h}")

    bcfr = mkdtemp("bcfr-")
    setup_bc_git(bcfr)
    with open(Path(bcfr, "src/haken-child.ts"), "a") as fh:
        fh.write("\n")
    with open(Path(bcfr, "src/haken-released.ts"), "a") as fh:
        fh.write("\n")
    fr_out = out_of(audit("--record-haken", bcfr))
    if re.search(r"^haken\s+record\s+id=C-011\s+src/haken-child\.ts:[0-9]+\s+parent=C-012\s+for-review$", fr_out, re.M) is None:
        fail(f"--record-haken must record for-review for C-011, got: {fr_out}")
    if "id=C-012" in fr_out:
        fail(f"--record-haken must not record a token on released parent C-012, got: {fr_out}")
    fmat = read(Path(bcfr, "docs/audit/claims-matrix.md"))
    c011 = "\n".join(l for l in fmat.splitlines() if "| C-011 " in l)
    if "| OK |" not in c011:
        fail(f"--record-haken must keep C-011 Verdict=OK, got: {c011}")
    if re.search(r"haken=for-review parent=C-012 evidence=src/haken-child\.ts:[0-9]+", c011) is None:
        fail(f"--record-haken must write Action for-review for C-011, got: {c011}")
    c012 = "\n".join(l for l in fmat.splitlines() if "| C-012 " in l)
    if re.search(r"hold|escalate|break|for-review", c012) is not None:
        fail(f"--record-haken must not write Haken on parent-only C-012, got: {c012}")

    bccol = mkdtemp("bccol-")
    setup_bc_git(bccol)
    colpath = Path(bccol, "docs/audit/claims-matrix.md")
    lines_out = []
    for line in read(colpath).splitlines():
        if line.startswith("| ID |"):
            lines_out.append("| ID | Claim | Source doc | Code evidence | Anchor | Severity | Verdict | Haken | Action |")
        elif line.startswith("|----"):
            lines_out.append("|----|-------|------------|---------------|--------|----------|---------|-------|--------|")
        elif line.startswith("| C-"):
            lines_out.append(line[:-len("| keep |")] + "|  | keep |" if line.endswith("| keep |") else line)
        else:
            lines_out.append(line)
    colpath.write_text("\n".join(lines_out) + "\n")
    with open(Path(bccol, "src/haken-hold.ts"), "a") as fh:
        fh.write("\n")
    col_out = out_of(audit("--record-haken", bccol))
    if "hold" not in col_out:
        fail(f"--record-haken Haken-col must still record hold, got: {col_out}")
    cmat = read(colpath)
    c010c = "\n".join(l for l in cmat.splitlines() if "| C-010 " in l)
    if "| OK |" not in c010c:
        fail(f"--record-haken Haken-col must keep Verdict=OK, got: {c010c}")
    if re.search(r"\|\s*hold\s*\|", c010c) is None:
        fail(f"--record-haken must fill existing Haken column, got: {c010c}")

    bchitl = mkdtemp("bchitl-")
    setup_bc_git(bchitl)
    before_hitl = read(Path(bchitl, "docs/audit/claims-matrix.md"))
    with open(Path(bchitl, "src/ok.ts"), "a") as fh:
        fh.write("\n")
    hitl = audit("--record-haken", bchitl)
    if hitl.returncode != 1:
        fail(f"--record-haken ambiguous must exit 1, got {hitl.returncode}")
    if not ("HITL" in hitl.stderr and "escalate vs break" in hitl.stderr):
        fail(f"--record-haken ambiguous must HITL escalate vs break, got: {hitl.stderr}")
    if "id=C-001" not in hitl.stderr:
        fail(f"--record-haken ambiguous must name C-001, got: {hitl.stderr}")
    if read(Path(bchitl, "docs/audit/claims-matrix.md")) != before_hitl:
        fail("--record-haken ambiguous must not write the matrix")

    bccap = mkdtemp("bccap-")
    setup_bc_git(bccap)
    cappath = Path(bccap, "docs/audit/claims-matrix.md")
    cappath.write_text(
        "".join(
            (line.replace("| keep |", "| keep · haken=break |") if line.startswith("| C-010 ") else line)
            for line in read(cappath).splitlines(True)
        )
    )
    before_cap = read(cappath)
    with open(Path(bccap, "src/haken-hold.ts"), "a") as fh:
        fh.write("\n")
    cap = audit("--record-haken", bccap)
    if cap.returncode != 1:
        fail(f"--record-haken captain disagree must exit 1, got {cap.returncode}")
    if not ("existing haken=break" in cap.stderr and "proposed=hold" in cap.stderr):
        fail(f"--record-haken captain disagree must HITL, got: {cap.stderr}")
    if "not date-wins" not in cap.stderr:
        fail(f"--record-haken captain disagree must say not date-wins, got: {cap.stderr}")
    if read(cappath) != before_cap:
        fail("--record-haken captain disagree must not overwrite C-010")

    bcins = mkdtemp("bcins-")
    setup_bc_git(bcins)
    with open(Path(bcins, "src/haken-new.ts"), "a") as fh:
        fh.write("\n")
    ins_out = out_of(audit("--record-haken", bcins))
    if re.search(r"^haken\s+insert\s+id=C-998\s+src/haken-new\.ts:[0-9]+\s+parent=C-002\s+hold$", ins_out, re.M) is None:
        fail(f"--record-haken must insert C-998 hold, got: {ins_out}")
    insmat = read(Path(bcins, "docs/audit/claims-matrix.md"))
    c998 = "\n".join(l for l in insmat.splitlines() if "| C-998 " in l)
    if "| Unverifiable |" not in c998:
        fail(f"--record-haken new id must be Unverifiable, got: {c998}")
    if "haken=hold" not in c998:
        fail(f"--record-haken new id must note haken=hold, got: {c998}")
    if "| OK |" in c998:
        fail(f"--record-haken must not invent Verdict=OK for new id, got: {c998}")

    bcnop = mkdtemp("bcnop-")
    setup_bc_git(bcnop)
    before_nop = read(Path(bcnop, "docs/audit/claims-matrix.md"))
    with open(Path(bcnop, "src/ok.py"), "a") as fh:
        fh.write("\n")
    nop_out = out_of(audit("--record-haken", bcnop))
    if nop_out.strip():
        fail(f"--record-haken parent-only must be empty stdout, got: {nop_out}")
    if read(Path(bcnop, "docs/audit/claims-matrix.md")) != before_nop:
        fail("--record-haken parent-only must not write the matrix")

    bcmh = mkdtemp("bcmh-")
    setup_bc_git(bcmh)
    before_mh = read(Path(bcmh, "docs/audit/claims-matrix.md"))
    with open(Path(bcmh, "src/malformed.ts"), "a") as fh:
        fh.write("\n")
    mh = audit("--record-haken", bcmh)
    if mh.returncode != 1:
        fail(f"--record-haken malformed must exit 1, got {mh.returncode}")
    if read(Path(bcmh, "docs/audit/claims-matrix.md")) != before_mh:
        fail("--record-haken malformed must not write the matrix")

    bcdc = mkdtemp("bcdc-")
    setup_bc_git(bcdc)
    before_dc = read(Path(bcdc, "docs/audit/claims-matrix.md"))
    with open(Path(bcdc, "src/ok.ts"), "a") as fh:
        fh.write("\n")
    with open(Path(bcdc, "src/untouched.ts"), "a") as fh:
        fh.write("\n")
    os.utime(Path(bcdc, "src/ok.ts"), (1577836800, 1577836800))
    os.utime(Path(bcdc, "src/untouched.ts"), (1798761599, 1798761599))
    dc = audit("--record-haken", bcdc)
    if dc.returncode != 1:
        fail(f"--record-haken conflict must exit 1, got {dc.returncode}")
    if not ("HITL" in dc.stderr and "not date-wins" in dc.stderr):
        fail(f"--record-haken conflict must HITL not date-wins, got: {dc.stderr}")
    if read(Path(bcdc, "docs/audit/claims-matrix.md")) != before_dc:
        fail("--record-haken conflict must not write (no date-wins)")
    ok("--record-haken hold/for-review + HITL refuse + no date-wins")

    # --cascade-recommend
    need(audit_src, "--cascade-recommend", "audit-claims.sh missing --cascade-recommend")
    bccr = mkdtemp("bccr-")
    setup_bc_git(bccr)
    before_cr = read(Path(bccr, "docs/audit/claims-matrix.md"))
    with open(Path(bccr, "src/haken-child.ts"), "a") as fh:
        fh.write("\n")
    with open(Path(bccr, "src/haken-released.ts"), "a") as fh:
        fh.write("\n")
    cr = audit("--cascade-recommend", bccr)
    cr_out = out_of(cr)
    cr_err = cr.stderr
    if re.search(r"^cascade\s+recommend\s+parent=C-012\s+child=C-011\s+src/haken-child\.ts:[0-9]+\s+for-review$", cr_out, re.M) is None:
        fail(f"--cascade-recommend must list C-012 → C-011 for-review, got: {cr_out}")
    for token in ("Recommend review: agent", "Trigger: cascade", "Class: for-review", "parent=C-012", "modes.md §6.9"):
        if token not in cr_out:
            fail(f"--cascade-recommend must emit {token}, got: {cr_out}")
    if re.search(r"Pointers:.*src/haken-child\.ts:[0-9]+", cr_out) is None:
        fail(f"--cascade-recommend must pointer child evidence, got: {cr_out}")
    if re.search(r"Pointers:.*src/haken-released\.ts:[0-9]+", cr_out) is None:
        fail(f"--cascade-recommend must pointer parent evidence, got: {cr_out}")
    if re.search(r"hold|escalate|break", cr_out) is not None:
        fail(f"--cascade-recommend must not invent hold/escalate/break, got: {cr_out}")
    if "haken-hold.ts" in cr_out:
        fail(f"--cascade-recommend must not walk to haken-hold.ts, got: {cr_out}")
    if not ("not listed" in cr_err and "no repo-wide" in cr_err):
        fail(f"--cascade-recommend must document the set-only gap, got: {cr_err}")
    if read(Path(bccr, "docs/audit/claims-matrix.md")) != before_cr:
        fail("--cascade-recommend must not write the matrix")

    bcpar = mkdtemp("bcpar-")
    setup_bc_git(bcpar)
    before_par = read(Path(bcpar, "docs/audit/claims-matrix.md"))
    with open(Path(bcpar, "src/haken-released.ts"), "a") as fh:
        fh.write("\n")
    par = audit("--cascade-recommend", bcpar)
    par_out, par_err = out_of(par), par.stderr
    for token in ("C-011", "haken-child.ts", "for-review"):
        if token in par_out:
            fail(f"--cascade-recommend parent-only must not emit {token}, got: {par_out}")
    if "not listed" not in par_err:
        fail(f"--cascade-recommend parent-only must document the gap, got: {par_err}")
    if read(Path(bcpar, "docs/audit/claims-matrix.md")) != before_par:
        fail("--cascade-recommend parent-only must not write the matrix")

    bccld = mkdtemp("bccld-")
    setup_bc_git(bccld)
    with open(Path(bccld, "src/haken-child.ts"), "a") as fh:
        fh.write("\n")
    cld_out = out_of(audit("--cascade-recommend", bccld))
    if "for-review" in cld_out:
        fail(f"--cascade-recommend child-only must not treat parent as released, got: {cld_out}")

    bchld = mkdtemp("bchld-")
    setup_bc_git(bchld)
    with open(Path(bchld, "src/haken-hold.ts"), "a") as fh:
        fh.write("\n")
    with open(Path(bchld, "src/ok.py"), "a") as fh:
        fh.write("\n")
    hld_out = out_of(audit("--cascade-recommend", bchld))
    if "for-review" in hld_out:
        fail(f"--cascade-recommend must not for-review when parent is adjusted, got: {hld_out}")

    bcmcr = mkdtemp("bcmcr-")
    setup_bc_git(bcmcr)
    with open(Path(bcmcr, "src/malformed.ts"), "a") as fh:
        fh.write("\n")
    with open(Path(bcmcr, "src/haken-child.ts"), "a") as fh:
        fh.write("\n")
    with open(Path(bcmcr, "src/haken-released.ts"), "a") as fh:
        fh.write("\n")
    mcr = audit("--cascade-recommend", bcmcr)
    if mcr.returncode != 1:
        fail(f"--cascade-recommend malformed must exit 1, got {mcr.returncode}")
    if "HITL" not in mcr.stderr:
        fail(f"--cascade-recommend malformed must HITL on stderr, got: {mcr.stderr}")
    if not all(t in mcr.stdout for t in ("cascade", "parent=C-012", "child=C-011")):
        fail(f"--cascade-recommend malformed must still print valid siblings, got: {mcr.stdout}")
    if "malformed.ts" in mcr.stdout:
        fail(f"--cascade-recommend malformed must not emit malformed rows as parsed, got: {mcr.stdout}")

    bccrc = mkdtemp("bccrc-")
    setup_bc_git(bccrc)
    with open(Path(bccrc, "src/haken-child.ts"), "a") as fh:
        fh.write("\n")
    with open(Path(bccrc, "src/haken-released.ts"), "a") as fh:
        fh.write("\n// @claim id=C-011 parent=C-012 plane=P0 status=changed\n")
    os.utime(Path(bccrc, "src/haken-child.ts"), (1577836800, 1577836800))
    os.utime(Path(bccrc, "src/haken-released.ts"), (1798761599, 1798761599))
    crc = audit("--cascade-recommend", bccrc)
    if crc.returncode != 1:
        fail(f"--cascade-recommend conflict must exit 1, got {crc.returncode}")
    if not ("HITL" in crc.stderr and "not date-wins" in crc.stderr):
        fail(f"--cascade-recommend conflict must HITL not date-wins, got: {crc.stderr}")
    if "child=C-011" in crc.stdout:
        fail(f"--cascade-recommend conflict must not pick a winner, got: {crc.stdout}")
    ok("--cascade-recommend for-review + set-only gap + HITL refuse + no date-wins")

    # --group-by provenance
    need(audit_src, "--group-by provenance", "audit-claims.sh missing --group-by provenance")
    prov = mkdtemp("prov-")
    git(prov, "init", "-q", "-b", "main")
    git(prov, "config", "user.email", "alice@example.com")
    git(prov, "config", "user.name", "Alice Human")
    os.makedirs(os.path.join(prov, "docs/audit"))
    os.makedirs(os.path.join(prov, ".github"))
    Path(prov, "docs/owned.md").write_text("---\nowner: alice\n---\n# Owned\n")
    Path(prov, "docs/orphan.md").write_text("orphan\n")
    Path(prov, "docs/codeowned.md").write_text("codeowned\n")
    Path(prov, "docs/audit/claims-matrix.md").write_text(
        "# Claims matrix\n\n| ID | Claim | Source doc | Anchor | Severity | Verdict | Steward | Action |\n"
        "|----|-------|------------|--------|----------|---------|---------|--------|\n"
        "| C-001 | x | docs/stewarded.md | `anchor.path=docs/stewarded.md` | normal | Missing | steward-bob | keep |\n"
    )
    Path(prov, "docs/stewarded.md").write_text("stewarded\n")
    Path(prov, ".github/CODEOWNERS").write_text("/docs/codeowned.md @docs-team\n")
    git(prov, "add", "-A")
    git(prov, "commit", "-qm", "init")
    git(prov, "config", "user.email", "41898282+github-actions[bot]@users.noreply.github.com")
    git(prov, "config", "user.name", "github-actions[bot]")
    with open(Path(prov, "docs/orphan.md"), "a") as fh:
        fh.write("dirty-bot >> docs/orphan.md\n") if False else fh.write("dirty-bot\n")
    git(prov, "add", "docs/orphan.md")
    git(prov, "commit", "-qm", "bot")
    for rel in ("docs/owned.md", "docs/codeowned.md", "docs/stewarded.md", "docs/orphan.md"):
        with open(Path(prov, rel), "a") as fh:
            fh.write("\n")
    Path(prov, "docs/untracked.md").write_text("untracked\n")
    before_owned = read(Path(prov, "docs/owned.md"))
    before_matrix = read(Path(prov, "docs/audit/claims-matrix.md"))
    prov_p = audit("--group-by", "provenance", prov)
    if prov_p.returncode != 0:
        fail(f"--group-by provenance must exit 0, got {prov_p.returncode} stderr={prov_p.stderr}")
    po = out_of(prov_p)
    checks = [
        (r"^provenance\s+path=docs/owned\.md\s+owner=alice\s+owner_src=frontmatter\s+first=human\s+last=human\s+action=keep$",
         "frontmatter owner alice"),
        (r"^provenance\s+path=docs/stewarded\.md\s+owner=steward-bob\s+owner_src=steward", "claim steward"),
        (r"^provenance\s+path=docs/codeowned\.md\s+owner=@docs-team\s+owner_src=codeowners", "CODEOWNERS"),
        (r"^provenance\s+path=docs/orphan\.md\s+owner=-\s+owner_src=-\s+first=human\s+last=bot/agent\s+action=propose-owner-or-archive$",
         "orphan + bot last bucket"),
        (r"^provenance\s+path=docs/untracked\.md\s+owner=-\s+owner_src=-\s+first=unknown\s+last=unknown\s+action=propose-owner-or-archive$",
         "untracked unknown"),
        (r"^group\s+owner=alice\s+owner_src=frontmatter", "group by TO-BE owner"),
        (r"^git\s+first=human\s+n=", "git first buckets"),
    ]
    for pattern, label in checks:
        if re.search(pattern, po, re.M) is None:
            fail(f"--group-by provenance must report {label}, got: {po}")
    if "owner=github-actions" in po:
        fail(f"--group-by provenance must not invent owner from git, got: {po}")
    if "alice@example.com" in po:
        fail(f"--group-by provenance must not dump raw email as a bucket, got: {po}")
    if read(Path(prov, "docs/owned.md")) != before_owned:
        fail("--group-by provenance must not write owner into files")
    if read(Path(prov, "docs/audit/claims-matrix.md")) != before_matrix:
        fail("--group-by provenance must not write the matrix (Missing stays Missing)")
    git(prov, "checkout", "-q", "--", "docs/owned.md", "docs/codeowned.md", "docs/stewarded.md", "docs/orphan.md")
    os.unlink(Path(prov, "docs/untracked.md"))
    clean_prov = out_of(audit("--group-by", "provenance", prov))
    if "path=docs/owned.md" in clean_prov:
        fail(f"--group-by provenance on clean tree must not walk, got: {clean_prov}")
    if audit("--group-by", prov).returncode != 2:
        fail("--group-by without provenance must exit 2")
    if audit("--group-by", "owners", prov).returncode != 2:
        fail("--group-by owners must exit 2")
    if audit("--group-by", "provenance", "--list-changed", prov).returncode != 2:
        fail("--group-by provenance + --list-changed must be exclusive")
    ok("--group-by provenance explicit owner + git buckets + no invent + no write")

    # GHA workflow + living-claims anchors
    if not (ROOT / ".github/workflows/docs-audit.yml").is_file():
        fail("missing .github/workflows/docs-audit.yml")
    wf = read(ROOT / ".github/workflows/docs-audit.yml")
    need(wf, "audit-claims.sh", "docs-audit.yml must invoke audit-claims.sh")
    need_no_re(wf, r"run:.*--(list-changed|list-claims|upsert-claims|record-haken|cascade-recommend|group-by)",
               "docs-audit.yml must not invoke change-set helpers (CI gate is whole-matrix)")
    need_re(read(ROOT / "docs/plans/knowledge-os/README.md"), r"\[x\].*\.github/workflows/docs-audit\.yml",
            "knowledge-os plan must mark the GitHub Actions example AC satisfied")
    LC = SKILL_DIR / "references/living-claims.md"
    if not LC.is_file():
        fail("missing references/living-claims.md")
    lc = read(LC)
    need(skill_text, "Living claims", "SKILL.md missing Living claims")
    need(modes_text, "Living claims", "modes.md missing Living claims")
    for token, label in (
        ("Narrative comments", "modes.md missing Narrative comments"),
        ("fact-vs-changed-symbol", "modes.md missing fact-vs-changed-symbol"),
        ("auto-delete", "modes.md missing auto-delete non-goal"),
        ("docs-universe", "modes.md missing docs-universe escape"),
        ("Valid-but-huge", "modes.md missing Valid-but-huge escape"),
        ("remeasure", "modes.md missing anti-snapshot remeasure"),
    ):
        need(modes_text, token, label)
    need_file(SKILL_DIR / "references/audit-template.md", "Severity", "audit-template missing Severity")
    ok("living-claims CI audit script + fixtures + GHA + skill anchors")

    if run(["bash", str(ROOT / "scripts/test-ci-surface.sh")]).returncode != 0:
        fail("test-ci-surface.sh failed")
    need(install_text, "ci-surface.sh", "install.sh must ship ci-surface.sh")
    need(lc, "vercel-ci.md", "living-claims.md must name the Vercel recipe")
    need(wf, "Structural claims audit", "docs-audit.yml job name drifted from the ci-surface matcher")
    ok("ci-surface detect/read + no-Actions Vercel build e2e")

    # ─── Go/no-go Gate A/B trail ───────────────────────────────────────────
    GN = SKILL_DIR / "references/go-nogo-template.md"
    if not GN.is_file():
        fail("missing references/go-nogo-template.md")
    need(modes_text, "Go/no-go", "modes.md missing Go/no-go")
    need(modes_text, "cannot be Go", "modes.md missing cannot be Go")
    need(modes_text, "living-claims CI", "modes.md missing living-claims CI dual-plane")
    need(skill_text, "Go/no-go", "SKILL.md missing Go/no-go")
    need(skill_text, "docs/ops/go-nogo.md", "SKILL.md missing docs/ops/go-nogo.md")
    need(qc, "Go/no-go", "quality-checklist missing Go/no-go")
    need_file(SKILL_DIR / "references/audit-template.md", "Go/no-go", "audit-template missing Go/no-go token")
    need_file(SKILL_DIR / "references/agents-md-template.md", "docs/ops/go-nogo.md", "agents-md-template missing docs/ops/go-nogo.md")
    ok("go/no-go Gate A/B trail anchors (template + modes + SKILL + QC + audit token)")

    # ─── Prototype → production Appendix A honesty map ────────────────────
    P2P = SKILL_DIR / "references/prototype-to-production.md"
    if not P2P.is_file():
        fail("missing references/prototype-to-production.md")
    p2p = read(P2P)
    for row in (
        "Data inventory | **audits**",
        "Threat model 1-pager | **out-of-scope (captain)**",
        "Runbooks SEV | **out-of-scope (captain)**",
        "Gate A/B signed | **out-of-scope (captain)**",
    ):
        need(p2p, row, f"prototype-to-production.md missing honest row: {row}")
    need(skill_text, "prototype-to-production.md", "SKILL.md missing prototype-to-production pointer")
    need(modes_text, "Prototype → production coverage", "modes.md missing §15 Prototype → production")
    need(modes_text, "## 14. Go/no-go decision trail", "modes.md must keep §14 as go/no-go")
    need(modes_text, "## 15. Prototype → production coverage", "modes.md missing §15 Appendix A (must not steal §14)")
    need(skill_text, "out-of-scope (captain)", "SKILL.md missing out-of-scope (captain)")
    need(qc, "Prototype → production", "quality-checklist missing Prototype → production")
    need(disc, "prototype-to-production.md", "skill-discovery missing prototype-to-production pointer")
    ok("Appendix A honesty map (SSOT + pointers; generate≠audit; §14 go/no-go kept)")

    # ─── §2 Mínimo product-domain pack (modes §16) ────────────────────────
    need(skill_text, "§2 Mínimo", "SKILL.md missing §2 Mínimo")
    need(skill_text, "Never invent product facts", "SKILL.md missing Never invent product facts")
    need(modes_text, "Never invent product facts", "modes.md missing Never invent product facts")
    need(qc, "never invent product facts", "quality-checklist missing never invent product facts")
    need(modes_text, "## 16. Product domain Mínimo", "modes.md missing §16 Product domain Mínimo heading")
    need(modes_text, "## 14. Go/no-go decision trail", "modes.md must keep §14 Go/no-go")
    need(modes_text, "## 15. Prototype → production coverage", "modes.md must keep §15 Appendix A (must not steal §14 or §15)")
    ok("§2 Mínimo pack anchors (modes §16 + SKILL + QC; §14 go/no-go + §15 Appendix A intact)")

    # ─── Production-harden DoD (modes §17) ────────────────────────────────
    need(skill_text, "Production-harden DoD", "SKILL.md missing Production-harden DoD")
    need(skill_text, "Intent=`production-harden`", "SKILL.md missing Intent=production-harden")
    need(modes_text, "## 17. Production-harden DoD", "modes.md missing §17 Production-harden DoD heading")
    need(modes_text, "## 14. Go/no-go decision trail", "modes.md must keep §14 Go/no-go (production-harden must not steal it)")
    need(modes_text, "## 15. Prototype → production coverage", "modes.md must keep §15 Appendix A")
    need(modes_text, "## 16. Product domain Mínimo", "modes.md must keep §16 §2 Mínimo")
    need(p2p, "Production-harden DoD", "prototype-to-production.md missing Production-harden DoD on Definition of Done row")
    ok("production-harden DoD anchors (modes §17 + SKILL + QC; §14/§15/§16 intact)")

    # ─── Sólido states/transitions (modes §18) ────────────────────────────
    need(skill_text, "Sólido states/transitions", "SKILL.md missing Sólido states/transitions")
    need(skill_text, "Never invent domain states", "SKILL.md missing Never invent domain states")
    need(modes_text, "## 18. Sólido states/transitions", "modes.md missing §18 Sólido states/transitions heading")
    need(modes_text, "## 14. Go/no-go decision trail", "modes.md must keep §14 Go/no-go (states/transitions must not steal it)")
    need(modes_text, "## 15. Prototype → production coverage", "modes.md must keep §15 Appendix A")
    need(modes_text, "## 16. Product domain Mínimo", "modes.md must keep §16 §2 Mínimo")
    need(modes_text, "## 17. Production-harden DoD", "modes.md must keep §17 production-harden DoD")
    ok("Sólido states/transitions anchors (modes §18 + SKILL + QC; §14/§15/§16/§17 intact)")

    # ─── Cold-agent readable (modes §19) ──────────────────────────────────
    need(skill_text, "Cold-agent readable", "SKILL.md missing Cold-agent readable")
    need(skill_text, "Never invent product intent", "SKILL.md missing Never invent product intent")
    need(modes_text, "## 19. Cold-agent readable", "modes.md missing §19 Cold-agent readable heading")
    need(modes_text, "## 14. Go/no-go decision trail", "modes.md must keep §14 Go/no-go (cold-agent must not steal it)")
    need(modes_text, "## 15. Prototype → production coverage", "modes.md must keep §15 Appendix A")
    need(modes_text, "## 16. Product domain Mínimo", "modes.md must keep §16 §2 Mínimo")
    need(modes_text, "## 17. Production-harden DoD", "modes.md must keep §17 production-harden DoD")
    need(modes_text, "## 18. Sólido states/transitions", "modes.md must keep §18 Sólido states/transitions")
    need_file(SKILL_DIR / "references/plan-template.md", "Next actions", "plan-template missing Next actions")
    need_file(SKILL_DIR / "references/plan-template.md", "Cold-agent readable", "plan-template missing Cold-agent readable")
    need_file(SKILL_DIR / "references/implementation-bridge.md", "Cold-agent readable", "implementation-bridge missing Cold-agent readable on promote")
    ok("Cold-agent readable anchors (modes §19 + SKILL + QC + templates; §14–§18 intact)")

    # ─── Plans layout (modes §20) ─────────────────────────────────────────
    need(skill_text, "Plans layout", "SKILL.md missing Plans layout")
    need(skill_text, "docs/plans/<github-login>", "SKILL.md missing docs/plans/<github-login>")
    need(skill_text, "_archive", "SKILL.md missing _archive")
    need(skill_text, "never invent", "SKILL.md missing never invent (Plans layout)")
    need(modes_text, "## 20. Plans layout", "modes.md missing §20 Plans layout heading")
    need(modes_text, "## 14. Go/no-go decision trail", "modes.md must keep §14 Go/no-go (plans layout must not steal it)")
    need(modes_text, "## 15. Prototype → production coverage", "modes.md must keep §15 Appendix A")
    need(modes_text, "## 16. Product domain Mínimo", "modes.md must keep §16 §2 Mínimo")
    need(modes_text, "## 17. Production-harden DoD", "modes.md must keep §17 production-harden DoD")
    need(modes_text, "## 18. Sólido states/transitions", "modes.md must keep §18 Sólido states/transitions")
    need(modes_text, "## 19. Cold-agent readable", "modes.md must keep §19 Cold-agent readable")
    plan_t = read(SKILL_DIR / "references/plan-template.md")
    need(plan_t, "docs/plans/<github-login>", "plan-template missing docs/plans/<github-login>")
    need(plan_t, "_archive", "plan-template missing _archive")
    desc = desc_start(fm)
    if not desc.startswith(f"v{ver} —"):
        fail(f"SKILL.md description must start with v{ver} —")
    ok("Plans layout anchors (modes §20 + SKILL + QC + templates; §14–§19 intact)")

    # ─── Provenance grouping (modes §6.11) ────────────────────────────────
    need(skill_text, "Provenance grouping", "SKILL.md missing Provenance grouping")
    need(skill_text, "--group-by provenance", "SKILL.md missing --group-by provenance")
    need(modes_text, "## 6.11 Provenance grouping", "modes.md missing §6.11 Provenance grouping heading")
    need(modes_text, "## 6.8 Reconcile classification", "modes.md must keep §6.8 (provenance must not steal reconcile)")
    need(modes_text, "## 20. Plans layout", "modes.md must keep §20 Plans layout")
    need(lc, "--group-by provenance", "living-claims.md missing --group-by provenance")
    if not desc.startswith(f"v{ver} —"):
        fail(f"SKILL.md description must start with v{ver} —")
    ok("Provenance grouping anchors (modes §6.11 + SKILL + QC + CLI; §6.8 and §14–§20 intact)")

    # ─── Vibe-proof-auditor bridge (modes §21) ────────────────────────────
    need(skill_text, "Vibe-proof-auditor bridge", "SKILL.md missing Vibe-proof-auditor bridge")
    need(skill_text, "vibe-proof HITL", "SKILL.md missing vibe-proof HITL")
    need(modes_text, "## 21. Vibe-proof-auditor bridge", "modes.md missing §21 Vibe-proof-auditor bridge heading")
    need(modes_text, "## 9. ArkGate bridge", "modes.md must keep §9 ArkGate (vibe-proof must not steal it)")
    need(modes_text, "## 20. Plans layout", "modes.md must keep §20 Plans layout")
    VPB = SKILL_DIR / "references/vibe-proof-bridge.md"
    if not VPB.is_file():
        fail("missing references/vibe-proof-bridge.md")
    else:
        need_file(VPB, "not a second SSOT", "vibe-proof-bridge.md missing not a second SSOT")
    if not desc.startswith(f"v{ver} —"):
        fail(f"SKILL.md description must start with v{ver} —")
    ok("Vibe-proof-auditor bridge anchors (modes §21 + SKILL + QC + reference; §9 and §14–§20 intact)")

    # ─── Pstack plan bridge (modes §22) ───────────────────────────────────
    need(skill_text, "Pstack plan bridge", "SKILL.md missing Pstack plan bridge")
    need(skill_text, "pstack HITL", "SKILL.md missing pstack HITL")
    need(modes_text, "## 22. Pstack plan bridge", "modes.md missing §22 Pstack plan bridge heading")
    need(modes_text, "## 21. Vibe-proof-auditor bridge", "modes.md must keep §21 vibe-proof (pstack must not steal it)")
    need(modes_text, "## 9. ArkGate bridge", "modes.md must keep §9 ArkGate (pstack must not steal it)")
    need(modes_text, "## 20. Plans layout", "modes.md must keep §20 Plans layout")
    PSB = SKILL_DIR / "references/pstack-bridge.md"
    if not PSB.is_file():
        fail("missing references/pstack-bridge.md")
    else:
        need_file(PSB, "not a second SSOT", "pstack-bridge.md missing not a second SSOT")
        need_file(PSB, "with checkpoint", "pstack-bridge.md missing with checkpoint")
    if not desc.startswith(f"v{ver} —"):
        fail(f"SKILL.md description must start with v{ver} —")
    ok("Pstack plan bridge anchors (modes §22 + SKILL + QC + reference; §9, §20, §21 intact)")

    if FAILS:
        print(f"\n❌ Hardening failed: {len(FAILS)} issue(s)")
        return 1
    print("\n✅ Skill hardening tests passed")
    return 0


if __name__ == "__main__":
    code = 1
    try:
        code = main()
    finally:
        cleanup()
    sys.exit(code)
