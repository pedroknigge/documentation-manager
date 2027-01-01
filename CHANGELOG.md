# Changelog

All notable changes to the **documentation-manager** skill package.

Format: keep entries scannable. Versions follow semver for the skill package (`SKILL.md` metadata).

## [Unreleased]

## [2.6.4] — 2027-01-01

### Added (fx host)

- **fx (Vercel, stable 0.0.21):** install docs, adoption matrix, skill discovery, site and `llms.txt` name fx. `install.sh` still writes `~/.agents/skills`, which fx reads; it detects `~/.fx` or `fx` on PATH and reports that host. Invoke with `$documentation-manager`. The skill prefers `AGENTS.md` because fx reads `AGENTS.md` (global `~/.fx/AGENTS.md`) and does not load a standalone `CLAUDE.md`. Do not also copy the skill into `~/.fx/skills` — duplicate names make `$documentation-manager` load neither. Installer smoke covers an fx-only home.

## [2.6.3] — 2026-12-27

### Changed (audit fixes + gate performance)

- **Audit fixes:** `ci-surface.sh --live` now cleans its temp tree on failure (trap `EXIT`; an explicit `exit` inside the function skipped the `RETURN` trap); `install.sh` `strip_block` keeps leading lines/blanks and fixes the `AGENTS.md` block in one pass; the dashboard skips archived plans at any `_archive/` depth.
- **Faster gate:** the validation suite and runtime CLI avoid fork storms — contract and relative-link checks are single-pass awk/bash (no grep per row/link), `audit-claims.sh` reads the claims matrix once and batches change-set hits, `detect-packages.sh` drops its Node startup, dashboard/meta parsing is pure bash. `validate-skill.sh` runs independent checks in parallel; test harnesses run as stdlib Python behind the same bash entry points.
- **Dependencies:** GitHub Actions pins updated to latest releases — `actions/configure-pages` v6.0.0, `actions/upload-pages-artifact` v5.0.1, `actions/deploy-pages` v5.0.1 (`actions/checkout` was already v7.0.1).
- **Measured evidence:** `scripts/bench-gate.py`; before/after numbers live in [docs/audit/perf-report.md](docs/audit/perf-report.md).

## [2.6.2] — 2026-12-27

### Fixed (read-only malformed @claim reporting)

- **`--list-claims` and `--cascade-recommend` keep valid siblings visible when a malformed `@claim` is in the change set.** Both still report each malformed line (HITL stderr) and exit 1; `--cascade-recommend` no longer exits before printing valid for-review rows. Write helpers (`--upsert-claims`, `--record-haken`) still refuse to write on malformed input. Closes #41 Finding B; docs now state this contract explicitly.

## [2.6.1] — 2026-12-06

### Changed (truth gate + one contract manifest)

- **Self-audit is now real:** `docs/audit/claims-matrix.md` (critical install/version/CI claims) runs in `docs-audit.yml` and locally in `validate-skill.sh`. The job no longer skips on this repo.
- **Three deterministic checks** run before the behavioral suite: relative links (`check-doc-links.sh`), fragment anchors (`check-doc-anchors.py`), and canonical version sync (SKILL/README/AGENTS/CHANGELOG; no competing current-version headers).
- **One prose contract:** `scripts/contract.tsv` (the package prose tokens) + `scripts/check-contract.sh`. The per-feature grep loops were removed from `validate-skill.sh` (−58% lines) and `test-skill-hardening.sh` (−13%) with assertion parity checked against the old loops.
- **Installer:** one clone for all destinations (was one per home), `trap` cleanup, staging + atomic swap, `DOCUMENTATION_MANAGER_REF` tag pin. `install-smoke.sh` asserts zero leaked clones and a surviving install after a failed clone.
- **Docs truth:** 10 broken links repaired after the v2.6 script move; shipped plans archived; roadmap release table removed (CHANGELOG is the history); stale version headers and the “npx wipes scripts” contradiction removed; README −35%.
- **ShellCheck:** 1 error + 10 warnings fixed (dead `case` branch, unused vars, non-literal grep, temp cleanup); ShellCheck runs in `release-gate`.
- **CI:** `actions/checkout` pinned to v7.0.1 by SHA.

## [2.6.0] — 2026-11-28

### Changed (context + verification, one restructure)

- **SKILL.md −61% bytes (44KB → 17KB) and modes.md −49% lines (1437 → 737).** Hot context per run drops ~45%: all 34 numbered rules collapsed to 13 invariants; every opt-in feature (bridges, dashboard, team, go/no-go, provenance) kept as behavior but routed out of the always-loaded body.
- **validate-skill.sh no longer forces the release parade into SKILL.md**: removed the 30 version-string greps ("2.5.13"…"2.5.24"); release history lives in CHANGELOG only.
- **audit-claims.sh bash-4 guard** with an actionable message (associative arrays break cryptically on macOS /bin/bash 3.2).
- **test-ci-surface.sh** runs the buildCommand with `bash -c` (login shell poisoned PATH and resolved bash 3.2).
- **survey-heuristics duplicate-README check** made filesystem-agnostic (case-insensitive count instead of a case-sensitive `[[ -f ]]` that can never pass on APFS).

## [2.5.x] — 2026-08-30 → 2026-11-27 (maintenance line, 30 patch releases collapsed)

One release train instead of thirty. **Behavior summary of the whole line** (details in git history `v2.5.1…v2.5.30`):

- **Knowledge OS incremental (on the 2.5.0 first increment):** living-claims change-set helpers grew to `--list-claims` / `--upsert-claims` / `--record-haken` / `--cascade-recommend` / `--group-by provenance` (opt-in provenance report; never invent owner from git); go/no-go Gate A/B trail (v2.5.4); Apéndice A honesty map (v2.5.5); §2 Mínimo (v2.5.6); production-harden DoD (v2.5.8); Sólido states/transitions (v2.5.9); cold-agent readable (v2.5.10); plans creator-folder layout + archive-on-finish (v2.5.11).
- **Bridges:** vibe-proof-auditor plan bridge, HITL propose (v2.5.15); pstack plan bridge, bake + HITL (v2.5.19).
- **Surfaces:** Vercel CI surface beside GitHub Actions — `ci-surface.sh detect/read` + build recipe (v2.5.22).
- **detect-stack fixes (mislabel class):** Cargo-primary stays `unknown` (#45); root `go.work` counts as the `go` token (#51); bounded nested-manifest probe (#56); Gradle/Maven roots stay `unknown` with a stderr gap naming the tool, and `detect-packages.sh` lists their modules (#62).
- **Dogfood telemetry:** nine anonymous sales-stats rows appended.
- **Internal de-dup (v2.5.30):** −522 tracked lines in `audit-claims.sh` / `PUBLISH.md` / `detect-packages.sh`; no behavior change.
- **Glance version:** final patch `2.5.30`; superseded by **2.6.0** (context restructure).

## [2.5.0] — 2026-08-30

### Added

- **Knowledge OS first increment (toward 100×):** living claims v0 + local CI structural audit  
- Procedure: `references/living-claims.md`; feature pack: [docs/features/living-claims/](docs/features/living-claims/README.md)  
- Air-gapped entrypoint: `scripts/audit-claims.sh` (fail on critical Contradicted)  
- Example workflow: `.github/workflows/docs-audit.yml`  
- install.sh remote refs include `living-claims.md`  

### Notes

- **Not** a second 10× (that shipped at v2.0) and **not** a full 100× Knowledge OS leap  
- Core stays local/air-gapped — no SaaS/control-plane in this release  
- Continues [knowledge-os](docs/plans/knowledge-os/README.md) epic after Fase 2 Bridge (v2.4.0)  

## [2.4.0] — 2026-07-17

### Added

- **Template telemetry (Slice D / Fase 2 Bridge complete):** opt-in local JSONL ledger  
- Privacy contract: default off, never-send (source/secrets/repo URLs), air-gapped no-op  
- Script: `scripts/template-telemetry.sh` (`status` / `record`) — no network tools  
- Modes §12 + SKILL rule 24; quality checklist  
- Feature pack: [docs/features/template-telemetry/](docs/features/template-telemetry/README.md)  

### Notes

- Network upload deferred (local ledger only in v2.4)  
- Completes Fase 2 Bridge slices A–D  

## [2.3.0] — 2026-07-17

### Added

- **Team governance (Slice C / Fase 2 Bridge):** optional `docs/team/` surface  
- Procedure: create vs link, integrate-first non-writes, hub pointer (anti-wiki)  
- Templates: `team-owners-template.md`, `team-approval-notes-template.md`  
- Modes §11 + SKILL rule 23; quality checklist + agents-md Team links  
- Feature pack: [docs/features/team-governance/](docs/features/team-governance/README.md)  
- install.sh remote refs include team templates  

### Notes

- Markdown only — no CODEOWNERS engine, merge bots, or BPM  
- Slice D (template telemetry) remains planned  

## [2.2.0] — 2026-07-17

### Added

- **Monorepo hubs (Slice B / Fase 2 Bridge):** package index + root hub as map  
- Detection signals: `pnpm-workspace.yaml`, `package.json` workspaces, `go.work`, multi-package dirs  
- Modes §0.4 + package non-writes when root-index only; multi-package coverage with **gap**  
- `scripts/detect-packages.sh` — lists package paths from real workspace signals  
- Fixture: `monorepo-thin/` (`packages/api`, `packages/web`)  
- Feature pack: [docs/features/monorepo-hubs/](docs/features/monorepo-hubs/README.md)  
- Hub template: Package index section in agents-md-template  

### Notes

- Orthogonal to polyglot stack detection (v2.1); stack may still run per package  
- Team governance (Slice C) and telemetry (Slice D) remain planned  

## [2.1.0] — 2026-07-17

### Added

- **Polyglot MVP (Slice A / Fase 2 Bridge):** stack detection for **Python**, **Go**, and Node/TS baseline  
- Tables: **Inventory by stack** + **Docs layout guidance by stack** in `references/skill-discovery.md`  
- Modes wiring: §0.3 + adopt/audit/from-zero use stack tables (no Node-only default)  
- `scripts/detect-stack.sh` — filesystem detector (`node-ts` / `python` / `go` / `unknown`)  
- Fixtures: `python-thin-repo/`, `go-thin-repo/` + hardening asserts  
- Feature pack: [docs/features/polyglot-mvp/](docs/features/polyglot-mvp/README.md)

### Notes

- Shared hub + `docs/` layout across stacks; monorepo multi-hub remains Slice B  
- Anti-hallucination: no invented ModuleIds/endpoints without code evidence  

## [2.0.0] — 2026-07-15

### Added

- **Adoption matrix** (`docs/adoption-matrix.md`) for tracking installs and ArkGate pairing honestly  
- **10× release pack** docs (`docs/features/tenx-v2-release/`)  
- Package marked **v2.0.0**: completes Fase 1 roadmap (bridge · autopilot v2 · dashboard · hardening · adoption)

### Included from 1.4–1.7 (rolled into the 10× line)

- ArkGate bridge (post-gate audit/sync, sensor not fusion)  
- Feature autopilot v2 (Kind spike/epic/redesign, Implementation bridge opt-in)  
- Knowledge dashboard (`scripts/generate-docs-dashboard.sh`)  
- Skill hardening (fixtures, golden mode anchors, version sync, discovery)

### Notes

- Markdown remains SSOT; generated HTML is gitignored  
- No auto-commit / auto-push  
- Pre-release: `./scripts/validate-skill.sh` (includes hardening)

## [1.7.0] — 2026-07-15

- Fixtures thin/mature/no-docs  
- `scripts/test-skill-hardening.sh` + golden autopilot anchors  
- `references/skill-discovery.md`  
- PUBLISH pre-release gate  

## [1.6.0] — 2026-07-15

- Static knowledge dashboard generator  
- modes §10 + `references/knowledge-dashboard.md`  

## [1.5.0] — 2026-07-15

- Feature autopilot v2  
- Implementation bridge (stubs opt-in)  

## [1.4.0] — 2026-07-15

- ArkGate bridge procedure  

## [1.3.0] — prior

- Plan mode + feature autopilot base  
- Intent integrate / audit / from-zero  
- Code wins audit matrix  
