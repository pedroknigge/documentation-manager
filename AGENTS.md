# AGENTS.md — documentation-manager (skill package)

**Status:** skill development repo · last updated 2026-12-27 · skill version **2.6.2**

## What this folder is

This workspace is the **source repository for the `documentation-manager` Agent Skill**.

| This repo **is** | This repo **is not** |
|------------------|----------------------|
| Development + packaging of the skill | A product app that consumes the skill as its main purpose |
| `SKILL.md`, templates, install/publish tooling | A greenfield app whose docs should be bootstrapped by default |
| What gets published to GitHub / installed via `npx skills` or `install.sh` | A substitute for a user’s project knowledge base |

When working here, assume you are **authoring or shipping the skill**, not running adopt/bootstrap on an unrelated product unless the user explicitly asks to dogfood.

## Layout (skill package)

```
documentation-manager/          ← this git root (skill development)
├── AGENTS.md                   ← this hub (for agents working ON the skill)
├── README.md                   ← human-facing install & overview
├── PUBLISH.md                  ← how to publish the package
├── install.sh                  ← classic installer
├── docs/                       ← meta knowledge (roadmap + plans for the skill itself)
│   ├── roadmap.md
│   └── plans/<slug>/          # historical (this repo); new writes: plans/<github-login>/<slug>/
├── scripts/                    ← validate / smoke
├── site/                       ← GitHub Pages landing page + llms.txt
├── tests/test_site.py          ← site version / link / fact checks
├── .github/workflows/          ← docs-audit.yml, release-gate.yml, pages.yml
└── skills/documentation-manager/
    ├── SKILL.md                ← skill entry (source of truth for behavior)
    └── references/             ← templates + mode procedures
```

`.agents/` is a **local host copy** (gitignored). Prefer editing `skills/documentation-manager/`, then reinstall/sync if hosts need the local copy.

## Instructions for AI agents

1. Read this hub and `skills/documentation-manager/SKILL.md` before changing skill behavior.
2. Edit the skill under **`skills/documentation-manager/`** (not a random consumer `docs/` tree).
3. Keep install paths, `PUBLISH.md`, and `README.md` aligned when the package surface changes.
4. Run `./scripts/validate-skill.sh` after structural or content changes to the skill tree. New required prose anchors go in `scripts/contract.tsv` (one row), not another grep loop.
5. Do **not** auto-commit or auto-push.
6. Write skill body / ecosystem-facing docs in **English** (ecosystem compatibility). User-facing generated content from the skill follows the **user's language** when the skill runs on a target project.
7. If asked to "document this project" **inside this repo**, clarify first: document the **skill package** (meta), or only change skill templates — do not invent a fake product vision for an app that does not exist.
8. Strategic direction for *this* package lives in [docs/roadmap.md](docs/roadmap.md) and [docs/plans/](docs/plans/). Do not invent a fake product roadmap for a consumer app.

## Release cadence (locked)

The release process must stay lighter than the change. **No PR for data rows:** dogfood/telemetry rows (`docs/sales-stats.json`) and trivial content updates land as **direct commits to `main`** — no PR, no review ceremony, no version bump, no CHANGELOG entry. **Version bumps only on behavior change:** a new semver (minor or patch) exists only when the skill's behavior for consumers changes; the CHANGELOG records it in **one entry per version**. **No per-batch disclaimers** ("not a new major", "glance version") — if that caveat matters, the version was wrong.

## Navigation

- Skill behavior: [skills/documentation-manager/SKILL.md](skills/documentation-manager/SKILL.md)
- Modes detail: [skills/documentation-manager/references/modes.md](skills/documentation-manager/references/modes.md)
- Quality bar: [skills/documentation-manager/references/quality-checklist.md](skills/documentation-manager/references/quality-checklist.md)
- **Roadmap (meta):** [docs/roadmap.md](docs/roadmap.md)
- Install for users: [README.md](README.md)
- Publish: [PUBLISH.md](PUBLISH.md)

## Features (shipped skill behavior)

| Feature | Path | Status |
|---------|------|--------|
| ArkGate bridge | [docs/features/arkgate-bridge/README.md](docs/features/arkgate-bridge/README.md) | Shipped (v1.4.0) |
| Feature autopilot 2.0 | [docs/features/feature-autopilot-v2/README.md](docs/features/feature-autopilot-v2/README.md) | Shipped (v1.5.0) |
| Knowledge dashboard | [docs/features/knowledge-dashboard/README.md](docs/features/knowledge-dashboard/README.md) | Shipped (v1.6.0) |
| Skill hardening | [docs/features/skill-hardening/README.md](docs/features/skill-hardening/README.md) | Shipped (v1.7.0) |
| 10× v2.0 release | [docs/features/tenx-v2-release/README.md](docs/features/tenx-v2-release/README.md) | Shipped (v2.0.0) |
| Polyglot MVP | [docs/features/polyglot-mvp/README.md](docs/features/polyglot-mvp/README.md) | Shipped (v2.1.0) |
| Monorepo hubs | [docs/features/monorepo-hubs/README.md](docs/features/monorepo-hubs/README.md) | Shipped (v2.2.0) |
| Team governance | [docs/features/team-governance/README.md](docs/features/team-governance/README.md) | Shipped (v2.3.0) |
| Template telemetry | [docs/features/template-telemetry/README.md](docs/features/template-telemetry/README.md) | **Withdrawn** (shipped v2.4.0; cut — not north star) |
| Living claims (KOS first increment) | [docs/features/living-claims/README.md](docs/features/living-claims/README.md) | Shipped (v2.5.0) |
| Go/no-go Gate A/B trail | [docs/features/go-nogo/README.md](docs/features/go-nogo/README.md) | Shipped (v2.5.4) |
| Vibe-proof plan bridge (HITL) | [skills/documentation-manager/references/vibe-proof-bridge.md](skills/documentation-manager/references/vibe-proof-bridge.md) | Shipped (v2.5.15) |
| Pstack plan bridge (bake + HITL) | [skills/documentation-manager/references/pstack-bridge.md](skills/documentation-manager/references/pstack-bridge.md) | Shipped (v2.5.19) |
| Vercel CI surface (docs-audit) | [docs/features/vercel-ci/README.md](docs/features/vercel-ci/README.md) | Shipped (v2.5.22) |

## Navigation (meta)

- Roadmap: [docs/roadmap.md](docs/roadmap.md)
- **Adoption matrix:** [docs/adoption-matrix.md](docs/adoption-matrix.md)
- Changelog: [CHANGELOG.md](CHANGELOG.md)

## Plans (skill evolution)

| Plan | Path | Status | Horizon |
|------|------|--------|---------|
| ArkGate bridge | [docs/plans/arkgate-bridge/README.md](docs/plans/arkgate-bridge/README.md) | Shipped → feature pack | 10× / v2 |
| Feature autopilot 2.0 | [docs/plans/feature-autopilot-v2/README.md](docs/plans/feature-autopilot-v2/README.md) | Shipped → feature pack | 10× / v2 |
| Knowledge dashboard | [docs/plans/knowledge-dashboard/README.md](docs/plans/knowledge-dashboard/README.md) | Shipped → feature pack | 10× / v2 |
| Skill hardening | [docs/plans/skill-hardening/README.md](docs/plans/skill-hardening/README.md) | Shipped → feature pack | 10× / v2 |
| **Phase 2 Bridge** | [docs/plans/phase-2-bridge/README.md](docs/plans/phase-2-bridge/README.md) | **Shipped** (A–D complete, v2.4.0) | Bridge |
| Knowledge OS | [docs/plans/knowledge-os/README.md](docs/plans/knowledge-os/README.md) | **First increment** (living-claims v0 + CI audit, v2.5.0); epic continues toward 100× | 100× (post-Bridge) |
| Vercel CI surface | [docs/plans/pedroknigge/_archive/vercel-ci/PLAN.md](docs/plans/pedroknigge/_archive/vercel-ci/PLAN.md) | **Shipped** (v2.5.22); plan archived | CI surface |

*(Historical plans in this repo stay at `docs/plans/<slug>/` — no bulk migrate. **New** writes: `docs/plans/<github-login>/<slug>/`; finished → `_archive/<slug>/`. Promote to `docs/features/<slug>/` when behavior lands in the skill tree.)*

## Scope reminder

| Context | Correct focus |
|---------|----------------|
| Editing this repo | Skill authoring, packaging, validation, release |
| User invokes skill **in another project** | That project’s `AGENTS.md` + `docs/` (see SKILL.md modes) |
