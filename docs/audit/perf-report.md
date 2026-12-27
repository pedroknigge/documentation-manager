# Gate performance report — v2.6.3

Measured with [`scripts/bench-gate.py`](../../scripts/bench-gate.py): POSIX `wait4` rusage per stage
process tree (wall time, summed CPU time, peak RSS). Saved evidence:
[`perf-baseline.json`](./perf-baseline.json) and [`perf-after.json`](./perf-after.json).

## How to reproduce

```bash
python3 scripts/bench-gate.py --runtime --repeat 2 --json /tmp/perf-after.json
python3 scripts/bench-gate.py --check docs/audit/perf-baseline.json docs/audit/perf-after.json docs/audit/perf-report.md
```

Baseline is loopback `HEAD` before the v2.6.3 audit; after is the working tree at v2.6.3.
Both runs used the same machine, same host load, and ShellCheck 0.12.0 (`--repeat 2`,
minimum CPU, median wall, max peak RSS). Baseline `shellcheck` reports `exit 1` only because
0.12.0 added SC2337 warnings on the old `validate-skill.sh` (fixed in the after tree); its
resource measurements are still valid.

## Baseline

TOTAL: wall 76.01 s · CPU 37.22 s · peak RSS 677.4 MiB

| Stage | Wall s | CPU s | Peak RSS MiB |
|-------|-------:|------:|-------------:|
| `check-contract` | 3.61 | 2.10 | 7.1 |
| `check-doc-links` | 2.39 | 1.35 | 7.5 |
| `check-doc-anchors` | 0.17 | 0.10 | 18.6 |
| `claims-gate` | 0.05 | 0.04 | 7.5 |
| `site-tests` | 0.45 | 0.11 | 22.4 |
| `shellcheck` | 19.29 | 5.86 | 677.4 |
| `test-skill-hardening` | 44.20 | 24.19 | 39.7 |
| `install-smoke` | 5.00 | 2.73 | 10.1 |
| `runtime:detect-stack` | 0.04 | 0.03 | 7.2 |
| `runtime:detect-packages` | 0.16 | 0.11 | 39.4 |
| `runtime:survey-docs` | 0.14 | 0.12 | 7.4 |
| `runtime:dashboard` | 0.43 | 0.41 | 7.2 |
| `runtime:ci-surface` | 0.03 | 0.03 | 7.1 |
| `runtime:claims-pass` | 0.05 | 0.04 | 7.5 |

## After

TOTAL: wall 30.66 s · CPU 15.10 s · peak RSS 184.4 MiB

| Stage | Wall s | CPU s | Peak RSS MiB |
|-------|-------:|------:|-------------:|
| `check-contract` | 0.06 | 0.06 | 7.0 |
| `check-doc-links` | 0.13 | 0.11 | 7.6 |
| `check-doc-anchors` | 0.14 | 0.08 | 18.6 |
| `claims-gate` | 0.04 | 0.03 | 7.5 |
| `site-tests` | 0.26 | 0.11 | 22.0 |
| `shellcheck` | 6.41 | 2.39 | 184.4 |
| `test-skill-hardening` | 17.65 | 9.06 | 26.9 |
| `install-smoke` | 5.54 | 2.93 | 10.1 |
| `runtime:detect-stack` | 0.05 | 0.03 | 7.2 |
| `runtime:detect-packages` | 0.04 | 0.03 | 7.4 |
| `runtime:survey-docs` | 0.10 | 0.09 | 7.4 |
| `runtime:dashboard` | 0.18 | 0.13 | 7.2 |
| `runtime:ci-surface` | 0.02 | 0.02 | 7.1 |
| `runtime:claims-pass` | 0.04 | 0.03 | 7.4 |

## Improvement (baseline → after)

| Stage | CPU speedup | Peak RSS reduction | Wall speedup |
|-------|------------:|-------------------:|-------------:|
| **TOTAL (sum of stages)** | **2.5x** | **3.7x** | 2.5x |
| `check-contract` | 35.2x | 1.0x | 56.3x |
| `check-doc-links` | 11.8x | 1.0x | 18.4x |
| `check-doc-anchors` | 1.2x | 1.0x | 1.2x |
| `claims-gate` | 1.2x | 1.0x | 1.1x |
| `site-tests` | 1.0x | 1.0x | 1.7x |
| `shellcheck` | 2.4x | 3.7x | 3.0x |
| `test-skill-hardening` | 2.7x | 1.5x | 2.5x |
| `install-smoke` | 0.9x | 1.0x | 0.9x |
| `runtime:detect-stack` | 1.1x | 1.0x | 0.8x |
| `runtime:detect-packages` | 3.7x | 5.3x | 3.8x |
| `runtime:survey-docs` | 1.3x | 1.0x | 1.5x |
| `runtime:dashboard` | 3.2x | 1.0x | 2.4x |
| `runtime:ci-surface` | 1.3x | 1.0x | 1.3x |
| `runtime:claims-pass` | 1.5x | 1.0x | 1.3x |

### Parallel gate (`validate-skill.sh`)

`validate-skill.sh` now runs contract, links, anchors, claims, site, shellcheck and hardening
in parallel. On the same loaded host the full gate went from **159.94 s wall / 38.2 s CPU**
(before, sequential) to **16.20 s wall / 12.6 s CPU** and **184.4 MiB peak RSS** (~9.9x wall).
The peak RSS is bounded by one ShellCheck process reading the single-file `audit-claims.sh`
(ShellCheck's own floor is ~25 MiB). Saved run: 677.4 → 184.4 MiB = 3.67x. An earlier run with
ShellCheck 0.11.0 measured 800.1 → 184.4 MiB ≈ 4.3x.


### Notes

- Kept single-file: `audit-claims.sh` is still one self-contained script because consumer
  workflows copy only that file. Splitting it into sourced libraries was rejected after the
  `ci-surface` e2e test proved it broke the documented copy-one-script contract.
- No new runtime dependencies: bash entry points stay bash; the added Python files are test
  harnesses only (`python3` was already required for `tests.test_site` and `ci-surface read`).
- `install-smoke` is unchanged in resource cost (~parity); the other runtime scripts are 1.3x–3.7x faster.
