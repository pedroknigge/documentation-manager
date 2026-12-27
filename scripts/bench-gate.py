#!/usr/bin/env python3
"""bench-gate.py — measure wall time, CPU time and peak RSS of the validation gate.

Runs each gate stage in its own process and measures the whole process tree
with wait4(2) rusage. No network, no third-party dependencies.

Usage:
  python3 scripts/bench-gate.py [--runtime] [--repeat N] [--json OUT] [--label NAME]

On Linux ru_maxrss is KiB; on macOS it is bytes. Output is always MiB.
"""
from __future__ import annotations

import argparse
import glob
import json
import os
import shutil
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RSS_DIV = 1024 * 1024 if sys.platform == "darwin" else 1024.0


def measure(argv: list[str], cwd: Path) -> dict:
    """Run argv in a direct child; return wall, CPU and peak RSS of that child tree."""
    out_fd, out_path = tempfile.mkstemp(prefix="bench-out-")
    err_fd, err_path = tempfile.mkstemp(prefix="bench-err-")
    start = time.monotonic()
    pid = os.fork()
    if pid == 0:  # child
        try:
            os.chdir(cwd)
            os.dup2(out_fd, 1)
            os.dup2(err_fd, 2)
            os.close(out_fd)
            os.close(err_fd)
            devnull = os.open(os.devnull, os.O_RDONLY)
            os.dup2(devnull, 0)
            os.execvp(argv[0], argv)
        except BaseException:
            os._exit(127)
    os.close(out_fd)
    os.close(err_fd)
    _, status, ru = os.wait4(pid, 0)
    wall = time.monotonic() - start
    code = os.waitstatus_to_exitcode(status) if hasattr(os, "waitstatus_to_exitcode") else status
    tail = ""
    try:
        if code != 0:
            with open(err_path, "r", errors="replace") as fh:
                tail = "".join(fh.readlines()[-8:])
    finally:
        os.unlink(out_path)
        os.unlink(err_path)
    return {
        "exit": code,
        "wall_s": round(wall, 4),
        "cpu_s": round(ru.ru_utime + ru.ru_stime, 4),
        "max_rss_mib": round(ru.ru_maxrss / RSS_DIV, 2),
        "stderr_tail": tail.strip(),
    }


def shellcheck_argv() -> list[str]:
    files = ["install.sh"]
    files += sorted(glob.glob(str(ROOT / "scripts/*.sh")))
    files += sorted(glob.glob(str(ROOT / "skills/documentation-manager/scripts/*.sh")))
    files += sorted(glob.glob(str(ROOT / "skills/documentation-manager/scripts/lib/*.sh")))
    return ["shellcheck", "-S", "warning"] + files


def gate_stages(with_runtime: bool) -> list[tuple[str, list[str]]]:
    stages: list[tuple[str, list[str]]] = [
        ("check-contract", ["bash", "scripts/check-contract.sh"]),
        ("check-doc-links", ["bash", "scripts/check-doc-links.sh"]),
        ("check-doc-anchors", ["python3", "scripts/check-doc-anchors.py"]),
        ("claims-gate", ["bash", "skills/documentation-manager/scripts/audit-claims.sh", "."]),
        ("site-tests", ["python3", "-m", "unittest", "tests.test_site"]),
        ("shellcheck", shellcheck_argv()),
        ("test-skill-hardening", ["bash", "scripts/test-skill-hardening.sh"]),
        ("install-smoke", ["bash", "scripts/install-smoke.sh"]),
    ]
    if with_runtime:
        tmp = tempfile.mkdtemp(prefix="bench-dash-")
        try:
            stages += [
                ("runtime:detect-stack", ["bash", "skills/documentation-manager/scripts/detect-stack.sh", "scripts/fixtures/thin-repo"]),
                ("runtime:detect-packages", ["bash", "skills/documentation-manager/scripts/detect-packages.sh", "scripts/fixtures/monorepo-thin"]),
                ("runtime:survey-docs", ["bash", "skills/documentation-manager/scripts/survey-docs.sh", "scripts/fixtures/survey-heuristics"]),
                ("runtime:dashboard", ["bash", "skills/documentation-manager/scripts/generate-docs-dashboard.sh", "scripts/fixtures/mature-repo", str(Path(tmp) / "dashboard.html")]),
                ("runtime:ci-surface", ["bash", "skills/documentation-manager/scripts/ci-surface.sh", "detect", "."]),
                ("runtime:claims-pass", ["bash", "skills/documentation-manager/scripts/audit-claims.sh", "scripts/fixtures/claims-pass"]),
            ]
        finally:
            shutil.rmtree(tmp, ignore_errors=True)
    return stages


def load_json(path: str) -> dict:
    with open(path, encoding="utf-8") as fh:
        return json.load(fh)


def check_reports(base_path: str, after_path: str, report_path: str) -> int:
    """Verify saved before/after evidence shows the promised gate improvements."""
    base = load_json(base_path)
    after = load_json(after_path)
    report = Path(report_path)
    failed = False

    def stage(doc: dict, name: str) -> dict:
        for row in doc.get("stages", []):
            if row.get("name") == name:
                return row
        raise KeyError(f"stage not found in {doc.get('label')!r}: {name}")

    checks = [
        ("total CPU speedup", base["total"]["cpu_s"], after["total"]["cpu_s"], 2.0),
        ("total peak RSS reduction", base["total"]["max_rss_mib"], after["total"]["max_rss_mib"], 3.0),
        ("check-contract CPU speedup", stage(base, "check-contract")["cpu_s"], stage(after, "check-contract")["cpu_s"], 10.0),
        ("check-doc-links CPU speedup", stage(base, "check-doc-links")["cpu_s"], stage(after, "check-doc-links")["cpu_s"], 5.0),
        ("shellcheck peak RSS reduction", stage(base, "shellcheck")["max_rss_mib"], stage(after, "shellcheck")["max_rss_mib"], 3.0),
        ("test-skill-hardening CPU speedup", stage(base, "test-skill-hardening")["cpu_s"], stage(after, "test-skill-hardening")["cpu_s"], 2.0),
        ("detect-packages CPU speedup", stage(base, "runtime:detect-packages")["cpu_s"], stage(after, "runtime:detect-packages")["cpu_s"], 2.0),
        ("detect-packages peak RSS reduction", stage(base, "runtime:detect-packages")["max_rss_mib"], stage(after, "runtime:detect-packages")["max_rss_mib"], 4.0),
        ("dashboard CPU speedup", stage(base, "runtime:dashboard")["cpu_s"], stage(after, "runtime:dashboard")["cpu_s"], 2.0),
    ]
    for label, before, now, floor in checks:
        ratio = before / now if now > 0 else 0.0
        if before <= 0 or now <= 0 or ratio < floor:
            print(f"FAIL {label}: {before} -> {now} (x{ratio:.2f}, need >= x{floor:.1f})")
            failed = True
        else:
            print(f"PASS {label}: {before} -> {now} (x{ratio:.2f})")

    if not report.is_file():
        print(f"FAIL report missing: {report}")
        failed = True
    else:
        text = report.read_text(encoding="utf-8")
        if "## Baseline" not in text or "## After" not in text:
            print("FAIL report must contain '## Baseline' and '## After' sections")
            failed = True
        for value in (
            f"{base['total']['cpu_s']:.2f}",
            f"{after['total']['cpu_s']:.2f}",
            f"{base['total']['max_rss_mib']:.1f}",
            f"{after['total']['max_rss_mib']:.1f}",
        ):
            if value not in text:
                print(f"FAIL report does not quote saved total value {value}")
                failed = True
    return 1 if failed else 0


def summarize_runs(runs: list[dict]) -> dict:
    if len(runs) == 1:
        return runs[0]
    # Median wall; min CPU/RSS are less noisy under host load.
    by = lambda k: sorted(r[k] for r in runs)
    wall = by("wall_s")
    cpu = by("cpu_s")
    rss = by("max_rss_mib")
    return {
        "exit": 0 if all(r["exit"] == 0 for r in runs) else next(r["exit"] for r in runs if r["exit"] != 0),
        "wall_s": wall[len(wall) // 2],
        "cpu_s": cpu[0],
        "max_rss_mib": rss[-1],
        "runs": len(runs),
    }


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--runtime", action="store_true", help="also measure runtime CLI scripts")
    ap.add_argument("--repeat", type=int, default=1)
    ap.add_argument("--json", metavar="OUT")
    ap.add_argument("--label", default="")
    ap.add_argument(
        "--check",
        nargs=3,
        metavar=("BASELINE_JSON", "AFTER_JSON", "REPORT_MD"),
        help="verify saved benchmark evidence and report; does not rerun stages",
    )
    args = ap.parse_args()
    if args.check:
        return check_reports(*args.check)

    stages = gate_stages(args.runtime)
    result: dict = {
        "label": args.label,
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "platform": sys.platform,
        "stages": [],
    }
    total_wall = total_cpu = 0.0
    peak_rss = 0.0
    failed = False
    for name, argv in stages:
        runs = [measure(argv, ROOT) for _ in range(max(1, args.repeat))]
        row = summarize_runs(runs)
        row["name"] = name
        result["stages"].append(row)
        ok = "ok" if row["exit"] == 0 else f"FAIL({row['exit']})"
        print(
            f"{name:24s} wall={row['wall_s']:7.2f}s cpu={row['cpu_s']:7.2f}s rss={row['max_rss_mib']:7.1f}MiB {ok}",
            flush=True,
        )
        if row["exit"] != 0:
            failed = True
            if row.get("stderr_tail"):
                print(row["stderr_tail"], file=sys.stderr)
        total_wall += row["wall_s"]
        total_cpu += row["cpu_s"]
        peak_rss = max(peak_rss, row["max_rss_mib"])
    result["total"] = {
        "wall_s": round(total_wall, 4),
        "cpu_s": round(total_cpu, 4),
        "max_rss_mib": round(peak_rss, 2),
    }
    print(
        f"{'TOTAL':24s} wall={total_wall:7.2f}s cpu={total_cpu:7.2f}s rss={peak_rss:7.1f}MiB"
    )
    if args.json:
        with open(args.json, "w", encoding="utf-8") as fh:
            json.dump(result, fh, indent=2)
            fh.write("\n")
        print(f"wrote {args.json}")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
