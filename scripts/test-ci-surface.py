#!/usr/bin/env python3
"""Unit + end-to-end tests for ci-surface.sh (Approach A)."""

import json
import os
import re
import shutil
import stat
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CI = ROOT / "skills/documentation-manager/scripts/ci-surface.sh"
FIX = ROOT / "scripts/fixtures/ci-surface"
VERCEL_FIX = ROOT / "scripts/fixtures/vercel-no-actions"
AUDIT = ROOT / "skills/documentation-manager/scripts/audit-claims.sh"

BASE_ENV = os.environ.copy()
BASE_ENV.pop("VERCEL", None)
FAILS = 0

RECIPE_LINE = (
    'root="$(git rev-parse --show-toplevel)" && '
    'bash "$root/scripts/audit-claims.sh" "$root" && bash "$root/build-app.sh"'
)
FORBIDDEN_FIXTURE_RE = re.compile(
    rb"github\.com/.+/.+|vercel\.app|[0-9a-f]{40}"
)
CHANGE_SET_FLAGS_RE = re.compile(
    r"--(list-changed|list-claims|upsert-claims|record-haken|cascade-recommend|group-by)"
)


def fail(message):
    global FAILS
    print(f"FAIL: {message}", file=sys.stderr)
    FAILS += 1


def ok(message):
    print(f"✓ {message}")


def add_exec(path):
    path.chmod(stat.S_IMODE(path.stat().st_mode) | 0o111)


def run_capture(args, *, env=None, cwd=None):
    proc = subprocess.run(
        args,
        env=BASE_ENV if env is None else env,
        cwd=cwd,
        text=True,
        stdout=subprocess.PIPE,
    )
    return proc.returncode, proc.stdout.rstrip("\n")


def run_checked(args, *, env=None, cwd=None):
    subprocess.run(
        args,
        env=BASE_ENV if env is None else env,
        cwd=cwd,
        check=True,
    )


def run_redirected(args, *, cwd, out_path, err_path, env=None):
    with (
        out_path.open("w", encoding="utf-8") as out_fh,
        err_path.open("w", encoding="utf-8") as err_fh,
    ):
        proc = subprocess.run(
            args,
            env=BASE_ENV if env is None else env,
            cwd=cwd,
            stdout=out_fh,
            stderr=err_fh,
            text=True,
        )
    return proc.returncode


def write_text(path, content):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")


def write_json(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8") as fh:
        json.dump(data, fh)


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def mkroot(parent):
    return Path(tempfile.mkdtemp(dir=parent))


def detect(root, env=None):
    _, out = run_capture(["bash", str(CI), "detect", str(root)], env=env)
    return out


def expect_read(root, fixture, want, label):
    rc, got = run_capture(
        ["bash", str(CI), "read", "--fixture", str(fixture), str(root)]
    )
    if rc != 0:
        fail(f"{label} read exited non-zero")
    if got != want:
        fail(f"{label}: got [{got}] want [{want}]")


def write_status_tree(dest, context, state, description):
    dest.mkdir(parents=True, exist_ok=True)
    write_json(
        dest / "status.json",
        {
            "state": state,
            "total_count": 1,
            "statuses": [
                {
                    "state": state,
                    "description": description,
                    "context": context,
                }
            ],
        },
    )
    write_json(dest / "check-runs.json", {"total_count": 0, "check_runs": []})
    write_json(dest / "deployments.json", [])


def copy_payload(src, dest, names=("status.json", "check-runs.json", "deployments.json")):
    for name in names:
        shutil.copyfile(src / name, dest / name)


def fixture_contains_forbidden():
    for base in (FIX, VERCEL_FIX):
        for dirpath, _dirnames, filenames in os.walk(base):
            for name in filenames:
                if name.endswith(".sh") or name == "README.md":
                    continue
                with open(os.path.join(dirpath, name), "rb") as fh:
                    if FORBIDDEN_FIXTURE_RE.search(fh.read()):
                        return True
    return False


def main():
    work = Path(tempfile.mkdtemp(prefix="ci-surface-tests."))
    try:
        for path in (
            CI,
            VERCEL_FIX / "build-app.sh",
            VERCEL_FIX / "simulate-control-plane.sh",
            AUDIT,
        ):
            add_exec(path)

        if not os.access(CI, os.X_OK):
            fail("missing ci-surface.sh")
        if shutil.which("python3") is None:
            fail("python3 is required")

        # Fixtures must stay anonymized: no absolute GitHub URLs, preview hosts, or raw SHAs.
        if fixture_contains_forbidden():
            fail("CI fixtures contain a URL, preview host, or raw SHA")

        _, got_recipe = run_capture(
            ["bash", str(CI), "recipe", "--build", 'bash "$root/build-app.sh"']
        )
        if got_recipe != RECIPE_LINE:
            fail(f"recipe mismatch: {got_recipe}")
        if CHANGE_SET_FLAGS_RE.search(got_recipe):
            fail("recipe must not pass change-set flags")
        try:
            got_build_command = read_json(VERCEL_FIX / "vercel.json")["buildCommand"]
        except (OSError, ValueError, KeyError, TypeError):
            got_build_command = None
        if got_build_command != RECIPE_LINE:
            fail("vercel.json buildCommand is not the recipe")
        ok("recipe is the whole-matrix gate plus the framework command")

        # ─── detect ──────────────────────────────────────────────────────────
        empty = mkroot(work)
        if detect(empty) != "surface=none":
            fail("empty tree should be surface=none")

        gha = mkroot(work)
        (gha / ".github/workflows").mkdir(parents=True)
        write_text(gha / ".github/workflows/docs-audit.yml", "name: docs-audit\n")
        if detect(gha) != "surface=github-actions":
            fail("workflow-only detect")

        vercel_only = mkroot(work)
        write_text(vercel_only / "vercel.json", "{}\n")
        if detect(vercel_only) != "surface=vercel":
            fail("vercel.json detect")
        (vercel_only / "vercel.json").unlink()
        (vercel_only / ".vercel").mkdir(parents=True)
        write_text(vercel_only / ".vercel/project.json", "{}\n")
        if detect(vercel_only) != "surface=vercel":
            fail(".vercel/project.json detect")
        shutil.rmtree(vercel_only / ".vercel")
        vercel_env = BASE_ENV.copy()
        vercel_env["VERCEL"] = "1"
        if detect(vercel_only, env=vercel_env) != "surface=vercel":
            fail("VERCEL=1 detect")
        write_text(vercel_only / "vercel.json", "{}\n")

        both = mkroot(work)
        (both / ".github/workflows").mkdir(parents=True)
        write_text(both / ".github/workflows/docs-audit.yml", "name: docs-audit\n")
        write_text(both / "vercel.json", "{}\n")
        if detect(both) != "surface=both":
            fail("both-surfaces detect")

        # This package ships Actions and no Vercel project file.
        if detect(ROOT) != "surface=github-actions":
            fail("package root should detect github-actions")
        ok("detect none / github-actions / vercel / both")

        # ─── read: pinned success, absent snapshot, synthetic verdicts ───────
        expect_read(vercel_only, FIX / "pass-vercel", "surface=vercel verdict=pass", "pinned pass")
        # No Vercel project file: the success payload is not this repo's surface.
        expect_read(
            empty, FIX / "pass-vercel", "surface=none verdict=absent", "payload without a surface"
        )
        expect_read(
            empty,
            FIX / "absent-actions-only",
            "surface=none verdict=absent",
            "actions-only snapshot, no surface",
        )
        expect_read(
            gha,
            FIX / "absent-actions-only",
            "surface=github-actions verdict=absent",
            "actions jobs are not docs-audit",
        )

        pending_dir = mkroot(work)
        write_status_tree(pending_dir, "Vercel", "pending", "Deployment is building")
        expect_read(
            vercel_only, pending_dir, "surface=vercel verdict=pending", "pending"
        )

        fail_dir = mkroot(work)
        write_status_tree(fail_dir, "Vercel", "failure", "Deployment has failed")
        expect_read(vercel_only, fail_dir, "surface=vercel verdict=fail", "failure state")

        err_dir = mkroot(work)
        write_status_tree(err_dir, "Vercel", "error", "Deployment has failed")
        expect_read(vercel_only, err_dir, "surface=vercel verdict=fail", "error state")

        skip_dir = mkroot(work)
        write_status_tree(skip_dir, "Vercel", "success", "Skipped")
        expect_read(
            vercel_only, skip_dir, "surface=vercel verdict=absent", "skipped description"
        )

        ign_dir = mkroot(work)
        write_status_tree(ign_dir, "Vercel", "success", "Ignored Build Step")
        expect_read(
            vercel_only, ign_dir, "surface=vercel verdict=absent", "ignored description"
        )

        can_dir = mkroot(work)
        write_status_tree(can_dir, "Vercel", "success", "Canceled")
        expect_read(
            vercel_only, can_dir, "surface=vercel verdict=absent", "canceled description"
        )

        unk_dir = mkroot(work)
        write_status_tree(unk_dir, "custom-ci", "success", "Deployment has completed")
        expect_read(
            vercel_only, unk_dir, "surface=vercel verdict=absent", "unknown context"
        )

        prefix_dir = mkroot(work)
        write_status_tree(
            prefix_dir, "Vercel – example", "success", "Deployment has completed"
        )
        expect_read(
            vercel_only,
            prefix_dir,
            "surface=vercel verdict=absent",
            "context must be exactly Vercel",
        )

        # Deployment created by vercel[bot] with inactive/canceled state, no commit status.
        bot_dir = mkroot(work)
        write_json(
            bot_dir / "status.json",
            {"state": "pending", "total_count": 0, "statuses": []},
        )
        write_json(bot_dir / "check-runs.json", {"total_count": 0, "check_runs": []})
        write_json(
            bot_dir / "deployments.json",
            [
                {
                    "id": 9,
                    "environment": "Preview",
                    "creator": {"login": "vercel[bot]", "type": "Bot"},
                    "statuses": [
                        {
                            "state": "inactive",
                            "description": "Canceled",
                            "environment": "Preview",
                            "creator": {"login": "vercel[bot]", "type": "Bot"},
                        }
                    ],
                }
            ],
        )
        expect_read(
            vercel_only,
            bot_dir,
            "surface=vercel verdict=absent",
            "vercel[bot] canceled deployment",
        )

        # Comments check success must not count as the deployment.
        comments_dir = mkroot(work)
        write_json(
            comments_dir / "status.json",
            {"state": "success", "total_count": 0, "statuses": []},
        )
        write_json(
            comments_dir / "check-runs.json",
            {
                "total_count": 1,
                "check_runs": [
                    {
                        "name": "Vercel Preview Comments",
                        "status": "completed",
                        "conclusion": "success",
                        "app": {"slug": "vercel"},
                    }
                ],
            },
        )
        write_json(comments_dir / "deployments.json", [])
        expect_read(
            vercel_only,
            comments_dir,
            "surface=vercel verdict=absent",
            "comments check is not the gate",
        )

        # Both surfaces.
        both_pass = mkroot(work)
        copy_payload(FIX / "pass-vercel", both_pass)
        runs = read_json(both_pass / "check-runs.json")
        runs["check_runs"].append(
            {
                "name": "Structural claims audit",
                "status": "completed",
                "conclusion": "success",
                "app": {"slug": "github-actions"},
            }
        )
        runs["total_count"] = len(runs["check_runs"])
        write_json(both_pass / "check-runs.json", runs)
        expect_read(both, both_pass, "surface=both verdict=pass", "both pass")

        both_fail = mkroot(work)
        copy_payload(both_pass, both_fail)
        status = read_json(both_fail / "status.json")
        status["state"] = "failure"
        for item in status["statuses"]:
            if item.get("context") == "Vercel":
                item["state"] = "failure"
                item["description"] = "Deployment has failed"
        write_json(both_fail / "status.json", status)
        deps = read_json(both_fail / "deployments.json")
        for dep in deps:
            for item in dep.get("statuses") or []:
                item["state"] = "failure"
                item["description"] = "Deployment has failed"
        write_json(both_fail / "deployments.json", deps)
        expect_read(
            both, both_fail, "surface=both verdict=fail", "vercel fail blocks actions pass"
        )

        both_absent = mkroot(work)
        write_json(
            both_absent / "status.json",
            {"state": "success", "total_count": 0, "statuses": []},
        )
        write_json(
            both_absent / "check-runs.json",
            {
                "total_count": 1,
                "check_runs": [
                    {
                        "name": "Structural claims audit",
                        "status": "completed",
                        "conclusion": "success",
                        "app": {"slug": "github-actions"},
                    }
                ],
            },
        )
        write_json(both_absent / "deployments.json", [])
        expect_read(
            both,
            both_absent,
            "surface=both verdict=absent",
            "actions pass with no vercel signal",
        )

        # Actions cancelled is absent, not fail.
        gha_cancel = mkroot(work)
        write_json(gha_cancel / "status.json", {"statuses": []})
        write_json(
            gha_cancel / "check-runs.json",
            {
                "check_runs": [
                    {
                        "name": "Structural claims audit",
                        "status": "completed",
                        "conclusion": "cancelled",
                        "app": {"slug": "github-actions"},
                    }
                ]
            },
        )
        write_json(gha_cancel / "deployments.json", [])
        expect_read(
            gha,
            gha_cancel,
            "surface=github-actions verdict=absent",
            "cancelled docs-audit job",
        )

        gha_fail = mkroot(work)
        write_json(gha_fail / "status.json", {"statuses": []})
        write_json(
            gha_fail / "check-runs.json",
            {
                "check_runs": [
                    {
                        "name": "Structural claims audit",
                        "status": "completed",
                        "conclusion": "failure",
                        "app": {"slug": "github-actions"},
                    }
                ]
            },
        )
        write_json(gha_fail / "deployments.json", [])
        expect_read(
            gha,
            gha_fail,
            "surface=github-actions verdict=fail",
            "failed docs-audit job",
        )

        gha_pend = mkroot(work)
        write_json(gha_pend / "status.json", {"statuses": []})
        write_json(
            gha_pend / "check-runs.json",
            {
                "check_runs": [
                    {
                        "name": "Structural claims audit",
                        "status": "in_progress",
                        "conclusion": None,
                        "app": {"slug": "github-actions"},
                    }
                ]
            },
        )
        write_json(gha_pend / "deployments.json", [])
        expect_read(
            gha,
            gha_pend,
            "surface=github-actions verdict=pending",
            "in-progress docs-audit job",
        )

        # --live does not call the network when gh is missing.
        live_env = BASE_ENV.copy()
        live_env["PATH"] = "/var/empty:" + live_env.get("PATH", "")
        with (empty / "live.err").open("w", encoding="utf-8") as err_fh:
            live_proc = subprocess.run(
                ["bash", str(CI), "read", "--live", str(empty)],
                env=live_env,
                stdout=subprocess.DEVNULL,
                stderr=err_fh,
            )
        live_rc = live_proc.returncode
        if live_rc != 2:
            fail(f"--live without gh must exit 2, got {live_rc}")
        ok("read pass / fail / pending / absent (skip, ignore, cancel, unknown, both)")

        # --live failure cleans its temp tree (trap EXIT, not trap RETURN: an
        # explicit exit inside the function used to leak the mktemp dir).
        leak_root = mkroot(work)
        leak_tmp = leak_root / "tmp"
        leak_bin = leak_root / "bin"
        leak_repo = leak_root / "repo"
        leak_tmp.mkdir()
        leak_bin.mkdir()
        leak_repo.mkdir()
        run_checked(["git", "-C", str(leak_repo), "init", "-q"])
        run_checked(["git", "-C", str(leak_repo), "config", "user.email", "t@e.st"])
        run_checked(["git", "-C", str(leak_repo), "config", "user.name", "t"])
        (leak_repo / "README.md").write_text("x\n", encoding="utf-8")
        run_checked(["git", "-C", str(leak_repo), "add", "README.md"])
        run_checked(["git", "-C", str(leak_repo), "commit", "-qm", "init"])
        run_checked(
            [
                "git", "-C", str(leak_repo), "remote", "add", "origin",
                "https://github.com/example/repo.git",
            ]
        )
        gh_stub = leak_bin / "gh"
        gh_stub.write_text("#!/usr/bin/env bash\nexit 1\n", encoding="utf-8")
        add_exec(gh_stub)
        mktemp_stub = leak_bin / "mktemp"
        mktemp_stub.write_text(
            "#!/usr/bin/env bash\n"
            'if [[ "${1:-}" == "-d" ]]; then\n'
            '  exec /usr/bin/mktemp -d "${MKTMP_BASE:?}/tmp.XXXXXX"\n'
            "fi\n"
            'exec /usr/bin/mktemp "$@"\n',
            encoding="utf-8",
        )
        add_exec(mktemp_stub)
        leak_env = BASE_ENV.copy()
        leak_env["PATH"] = f"{leak_bin}:{leak_env.get('PATH', '')}"
        leak_env["MKTMP_BASE"] = str(leak_tmp)
        leak_err = leak_root / "live-fail.err"
        with leak_err.open("w", encoding="utf-8") as err_fh:
            leak_proc = subprocess.run(
                ["bash", str(CI), "read", "--live", str(leak_repo)],
                env=leak_env,
                stdout=subprocess.DEVNULL,
                stderr=err_fh,
            )
        if leak_proc.returncode != 2:
            fail(f"--live gh failure must exit 2, got {leak_proc.returncode}")
        if "gh status read failed" not in leak_err.read_text(encoding="utf-8"):
            fail("--live gh failure must name the failed status read")
        leftovers = list(leak_tmp.iterdir())
        if leftovers:
            fail(f"--live failure leaked temp tree(s): {[p.name for p in leftovers]}")
        ok("--live gh failure cleans its temp tree")

        # Usage.
        use_proc = subprocess.run(
            ["bash", str(CI), "read"],
            env=BASE_ENV,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        use_rc = use_proc.returncode
        if use_rc != 2:
            fail(f"read without fixture must exit 2, got {use_rc}")
        use_proc = subprocess.run(
            ["bash", str(CI), "nosuch"],
            env=BASE_ENV,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        use_rc = use_proc.returncode
        if use_rc != 2:
            fail(f"unknown command must exit 2, got {use_rc}")

        # ─── E2E: no Actions, real buildCommand, simulated control plane ─────
        e2e = mkroot(work)
        shutil.copytree(VERCEL_FIX, e2e, dirs_exist_ok=True)
        for rel in ("scripts", "docs/audit", "packages/web"):
            (e2e / rel).mkdir(parents=True, exist_ok=True)
        shutil.copyfile(AUDIT, e2e / "scripts/audit-claims.sh")
        for path in (
            e2e / "scripts/audit-claims.sh",
            e2e / "build-app.sh",
            e2e / "simulate-control-plane.sh",
        ):
            add_exec(path)
        shutil.copyfile(
            ROOT / "scripts/fixtures/claims-fail/docs/audit/claims-matrix.md",
            e2e / "docs/audit/claims-matrix.md",
        )
        run_checked(["git", "-C", str(e2e), "init", "-q"])
        if (e2e / ".github").exists():
            fail("e2e fixture must not contain .github")
        if detect(e2e) != "surface=vercel":
            fail("e2e detect should be vercel")

        build_cmd = read_json(e2e / "vercel.json")["buildCommand"]
        # NOTE: plain `bash -c`, not `bash -lc` — a login shell would reset PATH via
        # /etc/profile and resolve `bash` to /bin/bash 3.2 on macOS, failing the gate
        # for environment reasons instead of behavior reasons (see audit-claims.sh guard).
        fail_rc = run_redirected(
            ["bash", "-c", build_cmd],
            cwd=e2e / "packages/web",
            out_path=e2e / "fail-build.out",
            err_path=e2e / "fail-build.err",
        )
        if fail_rc == 0:
            fail("failing matrix must make buildCommand exit non-zero")
        if (e2e / "build-stamp").exists():
            fail("framework build ran after a failing audit")

        fail_plane = e2e / "control-fail"
        run_checked(
            [
                "bash",
                str(e2e / "simulate-control-plane.sh"),
                str(fail_rc),
                str(FIX / "pass-vercel"),
                str(fail_plane),
            ]
        )
        _, fail_read = run_capture(
            ["bash", str(CI), "read", "--fixture", str(fail_plane), str(e2e)]
        )
        if fail_read != "surface=vercel verdict=fail":
            fail(f"e2e fail read: {fail_read}")

        shutil.copyfile(
            ROOT / "scripts/fixtures/claims-pass/docs/audit/claims-matrix.md",
            e2e / "docs/audit/claims-matrix.md",
        )
        pass_rc = run_redirected(
            ["bash", "-c", build_cmd],
            cwd=e2e / "packages/web",
            out_path=e2e / "pass-build.out",
            err_path=e2e / "pass-build.err",
        )
        if pass_rc != 0:
            fail(f"passing matrix must let buildCommand exit 0, got {pass_rc}")
        stamp_path = e2e / "build-stamp"
        pass_stamp = (
            stamp_path.read_text(encoding="utf-8").rstrip("\n")
            if stamp_path.exists()
            else ""
        )
        if pass_stamp != "FRAMEWORK_BUILD_RAN":
            fail("framework build did not run after a passing audit")

        pass_plane = e2e / "control-pass"
        run_checked(
            [
                "bash",
                str(e2e / "simulate-control-plane.sh"),
                str(pass_rc),
                str(FIX / "pass-vercel"),
                str(pass_plane),
            ]
        )
        _, pass_read = run_capture(
            ["bash", str(CI), "read", "--fixture", str(pass_plane), str(e2e)]
        )
        if pass_read != "surface=vercel verdict=pass":
            fail(f"e2e pass read: {pass_read}")

        print("E2E ci-surface")
        print("cwd=packages/web")
        print(f"buildCommand={build_cmd}")
        print(f"fail-build-exit={fail_rc}")
        print("fail-stamp=absent")
        print(f"fail-read={fail_read}")
        print(f"pass-build-exit={pass_rc}")
        print(f"pass-stamp={pass_stamp}")
        print(f"pass-read={pass_read}")
        ok("e2e no-Actions buildCommand + simulated Vercel control plane")
    finally:
        shutil.rmtree(work, ignore_errors=True)

    if FAILS != 0:
        print(f"ci-surface tests: {FAILS} failed", file=sys.stderr)
        return 1
    print("ci-surface tests passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
