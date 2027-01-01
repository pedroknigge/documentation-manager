# Claims matrix — documentation-manager

> Hub: [AGENTS.md](../../AGENTS.md)  
> **Code is source of truth.** This matrix is the CI input, not a second SSOT.  
> Procedure: [living-claims.md](../../skills/documentation-manager/references/living-claims.md) · template: [audit-template.md](../../skills/documentation-manager/references/audit-template.md)  
> **Gate:** `skills/documentation-manager/scripts/audit-claims.sh .` — fail on any **critical + Contradicted**.

**Date:** 2027-01-01  
**Scope:** project  
**Audit-scope:** full-tree (package surface; small and stable)  
**Intent:** audit  
**Auditor:** documentation-manager

## Summary

| Result | Count |
|--------|------:|
| OK | 10 |
| Partial | 0 |
| Missing | 0 |
| Contradicted | 0 |
| Unverifiable | 0 |

| Severity | Count |
|----------|------:|
| critical | 7 |
| normal | 3 |

**Top risks:** a stale install path, a version that disagrees across the four canonical files, or a CI gate that skips.

**Recommended next Intent:** sync after behavior changes.

## Claims matrix

| ID | Claim (quote or paraphrase) | Source doc | Code evidence | Anchor path | Anchor symbol | Anchor hash | Severity | Verdict | Action |
|----|----------------------------|------------|---------------|-------------|---------------|-------------|----------|---------|--------|
| C-001 | The package version is 2.6.4 and the four canonical files agree: `SKILL.md` metadata, README badge, AGENTS status, CHANGELOG section. | [SKILL.md](../../skills/documentation-manager/SKILL.md) | `metadata.version`, README `v2.6.4`, AGENTS `skill version **2.6.4**`, `## [2.6.4]` | `anchor.path=skills/documentation-manager/SKILL.md` | `metadata.version` | — | critical | OK | keep; `validate-skill.sh` checks it |
| C-002 | The runtime CLI ships inside the skill tree: `audit-claims.sh`, `ci-surface.sh`, `detect-stack.sh`, `detect-packages.sh`, `survey-docs.sh`, `generate-docs-dashboard.sh`. | [install.sh](../../install.sh) | `install_skill_tree()` mirrors `skills/documentation-manager/` | `anchor.path=skills/documentation-manager/scripts/audit-claims.sh` | — | — | critical | OK | keep |
| C-003 | The classic installer mirrors the whole skill tree and is order-safe with `npx`; it has no per-file copy list and no wipe step. | [install.sh](../../install.sh) | `install_skill_tree()` copies `${SRC}/` into a staging dir (`rsync -a`), verifies, then swaps via `mv`; header lines 9–17 | `anchor.path=install.sh` | `install_skill_tree` | — | critical | OK | keep |
| C-004 | The release gate runs validation and the install smoke test on every push and pull request. | [release-gate.yml](../../.github/workflows/release-gate.yml) | steps: `validate-skill.sh`, `install-smoke.sh` | `anchor.path=.github/workflows/release-gate.yml` | — | — | critical | OK | keep |
| C-005 | The docs audit parses the whole claims matrix (no change-set flags) and resolves the gate in both layouts: skill tree or consumer `scripts/`. | [docs-audit.yml](../../.github/workflows/docs-audit.yml) | conditional `audit-claims.sh` path; no `--list-*` flags | `anchor.path=.github/workflows/docs-audit.yml` | — | — | critical | OK | keep |
| C-006 | The claims gate is air-gapped; it uses no network tools or URLs. | [living-claims.md](../../skills/documentation-manager/references/living-claims.md) | `audit-claims.sh` has no `curl`, `wget`, `nc`, or `http(s)://` | `anchor.path=skills/documentation-manager/scripts/audit-claims.sh` | — | — | critical | OK | keep; `validate-skill.sh` rechecks |
| C-007 | Shipped plans live under `_archive/`; `vercel-ci` and `nested-manifest-probe` are archived with Status Shipped. | [vercel-ci plan](../plans/pedroknigge/_archive/vercel-ci/PLAN.md) | both plan folders exist under `_archive/`; Status Shipped | `anchor.path=docs/plans/pedroknigge/_archive/vercel-ci/PLAN.md` | — | — | normal | OK | keep |
| C-008 | `npx` and `install.sh` are order-safe; the package no longer claims that `npx` wipes `scripts/`. | [PUBLISH.md](../../PUBLISH.md) | update step 4 and installer header agree | `anchor.path=PUBLISH.md` | — | — | critical | OK | keep |
| C-009 | The primary install command is `npx skills add pedroknigge/documentation-manager`. | [README.md](../../README.md) | Install section, first bash code block after the agent prompt | `anchor.path=README.md` | — | — | normal | OK | keep |
| C-010 | Package-facing docs have no broken relative links; `check-doc-links.sh` checks root `*.md`, `docs/**`, and `SKILL.md`. | [check-doc-links.sh](../../scripts/check-doc-links.sh) | link checker passes on the package docs set | `anchor.path=scripts/check-doc-links.sh` | — | — | normal | OK | keep; runs in `validate-skill.sh` |
