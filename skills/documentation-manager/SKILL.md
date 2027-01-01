---
name: documentation-manager
description: >
  v2.6.4 — Use when bootstrapping, completing, updating, or auditing project
  documentation: AGENTS.md + docs/, ADRs, roadmap, plans, features, claims
  matrix, docs CI. Triggers: "document this project", "bootstrap docs",
  "sync docs", "audit docs", "docs vs code", "from zero", "new feature",
  "nueva feature", "promové el plan", "living claims", "go/no-go",
  "production-harden", /documentation-manager, $documentation-manager.
license: MIT
metadata:
  author: pedroknigge
  version: "2.6.4"
---

# Documentation Manager

Living project knowledge for humans and AI agents. **Code is the source of truth for *how* and for whether a claim is true.** `AGENTS.md` + `docs/` capture *what*, *why*, decisions, and plans — they never override code.

## Core invariants (all modes)

1. **One hub.** Prefer `AGENTS.md`; extend the existing hub (extend `CLAUDE.md` or add `AGENTS.md` and cross-link — never three competing hubs). fx reads `AGENTS.md` (global `~/.fx/AGENTS.md`) and does not load a standalone `CLAUDE.md`; when the only hub is `CLAUDE.md`, add or cross-link `AGENTS.md` so fx sees the same hub. Every generated doc links back with relative links.
2. **Code wins on conflict.** Failed structural claims become Contradicted/Missing. Never invent code to match docs, and no endpoints/tables/ModuleIds/framework claims without code evidence (anti-hallucination).
3. **Intent first** on project-level work: `integrate | audit | from-zero`, plus the `production-harden` overlay. See Step 0. Not required for pure feature/plan/sync.
4. **Integrate-first.** The recommended tree is a **proposal**; if the repo evolved its layout, **adopt the evolved layout** — never force templates over the captain ([ADR-0002](../../docs/adr/0002-knowledge-enslavement-captain.md), modes §2). **Silent structure rewrite** of an evolved layout is forbidden; reshape requires HITL.
5. **Default non-writes** (feature/plan): project `product-vision`, `requirements`, existing ADRs, unrelated feature packs. Announce non-writes even when the user did not list them.
6. **Audit reads are diff-first** (modes §6.0): the git change set only; never a full-tree read unless the user opts in. Valid-but-huge sets → announce `Audit-scope: docs-universe` and constrain to hub + `docs/` (or sandbox).
7. **Missing stays Missing.** No greenwash; empty headings / leftover TBD = Partial. No hardcoded counts (anti-snapshot: a published count carries its remeasure command, or is omitted).
8. **Cold-agent readable** (modes §19): every written plan / feature / promote must recover **intent, success criteria, non-goals, next actions** from the file alone. "As we discussed" / chat-only pointers are forbidden.
9. **One authority per topic**; prefer **Superseded by** notes over deletion; **no living contradictions** — AS-IS facts win by code, TO-BE intent keeps one living SSOT, date never auto-wins (modes §6.8, ADR-0002).
10. **Human is captain.** HITL when unclear. Recommend review, never auto-assign / notify / merge (modes §6.9). Report narrative comments, never auto-edit (modes §6.10). No auto-commit or auto-push.
11. **Opt-in features never silently auto-run.** Bridges and reports are one HITL propose (vibe-proof HITL, pstack HITL) — no silent auto-run (modes §21–§22).
12. **Write generated content in the user's language** (repo-dominant). Skill body stays English for ecosystem compatibility.

## Step 0 — Detect scope, mode, and Intent

**Scope:** `project` (whole product) · `feature` (named surface **with code**) · `plan` (new feature/epic **before or without** solid code) · `hybrid` (feature/plan when no hub yet).

**Mode:** `bootstrap` (greenfield, no docs) · `adopt` (code exists, docs thin/drifted) · `audit` ("audit docs", "docs vs code"; **diff-first**) · `plan` · `feature` · `sync` (post-change doc updates) · `roadmap`.

**Intent** (project-level only): `integrate` → adopt-integrate or adopt-full; `audit` → reconciliation matrix; `from-zero` → full KB from **code** (old docs = hypothesis; sandbox first-class); `production-harden` → DoD overlay on sync/audit (modes §17). When Intent=`production-harden`, announce **Production-harden DoD** (`applied | n/a`) and whether the domain change updated claims/matrix.

**Inference (do not over-ask):** "nueva feature X" / "documentá X" → **Feature autopilot** (plan if no code, feature if code; Kind from phrasing). "implementá X" / "generá stubs" → autopilot + **Implementation bridge** opt-in (stubs only when asked). "toda nueva en `test/`" → from-zero, `Out: sandbox:test/`. "mejorá / integrá / indexá" on a mature repo → integrate. "auditar docs" → audit. Ambiguous project work with existing `docs/` → ask once: integrate | audit | from-zero (never add production-harden to that fork — infer it from phrases). "after ark-check" / gate just ran → sync or audit with **ArkGate bridge**. "dashboard" → [knowledge-dashboard.md](references/knowledge-dashboard.md). "owners / team docs" → [team-governance.md](references/team-governance.md) (modes §11). "living claims / truth score / docs CI" → [living-claims.md](references/living-claims.md) (modes §13). "go/no-go / Gate A / Gate B" → [go-nogo-template.md](references/go-nogo-template.md), write `docs/ops/go-nogo.md` (modes §14). "Apéndice A / production checklist" → honesty map [prototype-to-production.md](references/prototype-to-production.md) (modes §15; generates vs audits vs out-of-scope (captain); never invent artifacts). "JTBD / mínimo" → **§2 Mínimo** propose or presence audit (modes §16; Never invent product facts). "states/transitions / Sólido" → modes §18 (Never invent domain states). "cold-agent" → modes §19 (Never invent product intent). "archive plan / new plan path" → **Plans layout** (modes §20). "provenance / group-by owner" → `--group-by provenance` (modes §6.11). "vibe-proof / asegurá huecos" **in a plan session** → [vibe-proof-bridge.md](references/vibe-proof-bridge.md) (modes §21). "pstack / /architect" **in a plan session** → [pstack-bridge.md](references/pstack-bridge.md) (modes §22).

If still ambiguous after inference, ask once. Load procedures from [references/modes.md](references/modes.md).

**Announce before writing** (one line):

```text
Scope: <x> | Mode: <y> | Intent: <i|n/a> | Maturity: <thin|mixed|mature|n/a> | Out: <root|sandbox:path> | Stack: <s|unknown|n/a> | Monorepo: <yes|no|n/a> | ArkGate: <none|detected> | Slug: <slug|n/a>
```

When **integrate**, list non-writes + whether layout was **adopted** or **proposed**. When **audit**, list matrix path, Audit-scope (`diff-first` | `docs-universe` | `full-tree` opt-in), change-set size, top contradictions. When **plan/feature**, list path + non-writes + **Cold-agent readable** (`applied|gap|HITL`). Plan sessions additionally announce: **Plans layout** (`creator:<login>|HITL|archived`), **Vibe-proof** (`n/a | skip:<…> | HITL | mandate | folded`), **Pstack** (`n/a | skip:absent|declined | HITL | folded`), pstack bake (`subtract-before-add` applied). Full output contract: modes.md **Completion template**.

## Workflow (all modes)

1. **Step 0** — scope, mode, Intent, maturity, Out, slug; detect **Polyglot stack detection** + **Monorepo hubs** for project work ([skill-discovery.md](references/skill-discovery.md)).
2. **Code first** — stack-aware inventory (never Node-only assumptions on Python/Go); monorepo → root hub as map + **Package index**. Case-insensitive README (`Readme.md` counts); real ADR homes only (never `*adr*` globs; source files are not ADRs); cold-start claim scope = `docs/` + root markdown + `.github`, **excluding** `examples/**` unless opted in (**Cold-start survey heuristics**). Ark detected → enrich per [arkgate-bridge.md](references/arkgate-bridge.md).
3. **Audit / reconciliation** when Intent=audit or drift suspected — **diff-first** ([modes.md §6](references/modes.md#6-audit-project-or-feature), [audit-template.md](references/audit-template.md)): living-claims matrix (`anchor.path`, severity `critical|normal`, verdicts OK/Partial/Missing/Contradicted/Unverifiable); local gate [audit-claims](references/living-claims.md) fails on critical Contradicted; CI surfaces = GitHub Actions example + opt-in Vercel ([vercel-ci.md](references/vercel-ci.md)). In-set agent plans/MDs → reconcile classification (modes §6.8); cascades → modes §6.7; review needs → modes §6.9; narrative comments → **report-first** (modes §6.10).
4. **Plan files** — creates/updates **and** non-writes (defaults in modes §3.2).
5. **Load templates** → write/edit → hub pass.
6. **Summary** — announce line + files + non-writes + matrix stats + suggested next Intent. **No auto-commit.**

### Mode router

| Mode / feature | Procedure | Reference |
|---|---|---|
| bootstrap / **from-zero** | modes §1, §7 | [agents-md-template.md](references/agents-md-template.md) |
| adopt / **adopt-integrate** | modes §2 (maturity → adopt-full or integrate) | [agents-md-template.md](references/agents-md-template.md) |
| audit (+ cascade / reconcile / comments / provenance) | modes §6 | [audit-template.md](references/audit-template.md), [living-claims.md](references/living-claims.md) |
| **Plan mode / feature** (autopilot, Kind, promote, plans layout) — path `docs/plans/<github-login>/<slug>/` or `docs/features/<slug>/` | modes §3, §20 | [plan-template.md](references/plan-template.md), [feature-readme-template.md](references/feature-readme-template.md) |
| sync / roadmap | modes §4–5 | — |
| ArkGate bridge | modes §9 | [arkgate-bridge.md](references/arkgate-bridge.md) |
| Knowledge dashboard | modes §10 | [knowledge-dashboard.md](references/knowledge-dashboard.md) |
| Team governance | modes §11 | [team-governance.md](references/team-governance.md) |
| Living claims + docs CI | modes §13 | [living-claims.md](references/living-claims.md), [vercel-ci.md](references/vercel-ci.md) |
| Go/no-go Gate A/B | modes §14 | [go-nogo-template.md](references/go-nogo-template.md) |
| Prototype → production coverage (Apéndice A) | modes §15 | [prototype-to-production.md](references/prototype-to-production.md) |
| §2 Mínimo (product domain) | modes §16 | [audit-template.md](references/audit-template.md) |
| Production-harden DoD | modes §17 | [quality-checklist.md](references/quality-checklist.md) |
| Sólido states/transitions | modes §18 | [audit-template.md](references/audit-template.md) |
| Cold-agent readable | modes §19 | [plan-template.md](references/plan-template.md) |
| Vibe-proof-auditor bridge | modes §21 | [vibe-proof-bridge.md](references/vibe-proof-bridge.md) |
| Pstack plan bridge (bake + HITL) | modes §22 | [pstack-bridge.md](references/pstack-bridge.md) |
| Implementation bridge (stubs opt-in) | modes §3.8 | [implementation-bridge.md](references/implementation-bridge.md) |
| Feature autopilot decision table | modes §3.0–3.1 | — |

## Recommended layout (proposal)

This tree is a **proposal** (bootstrap / from-zero / adopt-full on thin docs). If the repo evolved a different layout, **adopt it** — never force it over the captain (modes §2).

```
project-root/
├── AGENTS.md
└── docs/
    ├── product-vision.md      # bootstrap / from-zero / adopt-full
    ├── requirements.md
    ├── architecture.md
    ├── roadmap.md
    ├── team/                  # optional (modes §11): OWNERS.md, approval-notes.md
    ├── audit/claims-matrix.md # optional (Intent audit)
    ├── adr/                   # package / project ADRs
    ├── ops/go-nogo.md         # optional (go/no-go Gate A/B trail)
    ├── plans/<github-login>/<slug>/README.md   # new plan writes (modes §20)
    ├── plans/<github-login>/_archive/<slug>/   # finished plans (archive-on-finish)
    └── features/<slug>/       # code-backed feature packs
```

Supporting docs only when justified (except from-zero, which may create a full minimal core set).

### Artifact matrix (summary)

| Artifact | from-zero | integrate (mature) | audit | plan | feature | sync |
|----------|-----------|--------------------|-------|------|---------|------|
| Hub | create | extend / index | update status optional | link Plans | link | if needed |
| Core narrative docs | yes | **no rewrite** | read only | **no** | **no** | if impact |
| Coverage matrix | yes | **required** | part of inventory | row optional | row | update |
| Claims matrix | optional pre | recommended if drift | **required** | n/a | scoped | if drift |
| Feature packs | key domains | gaps / entries | unless asked | until promote | **required** | if impact |
| Cold-agent readable | if writing | if writing | gap/HITL | **required** | **required** | if writing |
| Parallel full tree | sandbox ok | **forbidden** at root | n/a | n/a | n/a | n/a |

## Quality bar

Follow [quality-checklist.md](references/quality-checklist.md) (Coverage matrix, Mature-repo, Snapshots, Intent, Feature autopilot / plan, Implementation bridge, ArkGate bridge, Knowledge dashboard, Polyglot stack detection, Monorepo hubs, Team governance, Living claims, Narrative comments, Go/no-go, Prototype → production, §2 Mínimo, Production-harden DoD, Sólido states/transitions, Cold-agent readable, Plans layout, Provenance grouping, Vibe-proof-auditor bridge, Pstack plan bridge). **Anti-snapshot:** no hardcoded table/route/endpoint counts.

## Skill hardening (maintainers)

Run `scripts/validate-skill.sh` + `scripts/test-skill-hardening.sh` before release; agents detect install/version via [skill-discovery.md](references/skill-discovery.md) and suggest reinstall when outdated (no silent auto-patch).

## Templates & references

| File | Use |
|------|-----|
| [references/agents-md-template.md](references/agents-md-template.md) | Hub + Surface coverage + Package index |
| [references/adr-template.md](references/adr-template.md) | ADRs |
| [references/architecture-template.md](references/architecture-template.md) | Architecture |
| (requirements conventions) | RF-IDs + evidence (modes §8) |
| [references/plan-template.md](references/plan-template.md) | **Plan mode** (`docs/plans/<github-login>/<slug>/`) |
| [references/implementation-bridge.md](references/implementation-bridge.md) | **Implementation bridge** (Stage B, stubs opt-in) |
| [references/feature-readme-template.md](references/feature-readme-template.md) | Feature entry (Canonical authority) |
| [references/feature-cluster-template.md](references/feature-cluster-template.md) | Cluster index |
| [references/status-taxonomy.md](references/status-taxonomy.md) | Status tokens (`Real`, `Dual`, `Planned`, …) |
| [references/audit-template.md](references/audit-template.md) | Claims matrix + living-claims columns |
| [references/living-claims.md](references/living-claims.md) | **Living claims v0** (anchors, severity, truth score vs CI) |
| [references/modes.md](references/modes.md) | Full mode procedures |
| [references/arkgate-bridge.md](references/arkgate-bridge.md) | **ArkGate bridge** (detect, post-gate, violation→claim) |
| [references/vibe-proof-bridge.md](references/vibe-proof-bridge.md) | **Vibe-proof-auditor bridge** (plan HITL propose / mandate fold) |
| [references/pstack-bridge.md](references/pstack-bridge.md) | **Pstack plan bridge** (always-on bake + HITL fold) |
| [references/knowledge-dashboard.md](references/knowledge-dashboard.md) | **Knowledge dashboard** (static HTML view; score advisory) |
| [references/skill-discovery.md](references/skill-discovery.md) | **Discovery / upgrade** + Polyglot + Monorepo hubs + Cold-start survey heuristics |
| [references/team-governance.md](references/team-governance.md) | **Team governance** (create/link, non-writes) |
| [references/team-owners-template.md](references/team-owners-template.md) | Consumer `docs/team/OWNERS.md` |
| [references/team-approval-notes-template.md](references/team-approval-notes-template.md) | Consumer `docs/team/approval-notes.md` |
| [references/go-nogo-template.md](references/go-nogo-template.md) | Consumer `docs/ops/go-nogo.md` (Gate A/B trail) |
| [references/quality-checklist.md](references/quality-checklist.md) | Done criteria (all sections above) |
| [references/prototype-to-production.md](references/prototype-to-production.md) | **Apéndice A honesty map** (generates / audits / captain) |

## When NOT to use / defaults

- Pure code with no doc intent; throwaway notes outside the repo.
- **Silent overwrite** of productive SSOT without Intent from-zero or explicit user order.
- **Silent structure rewrite** of an evolved layout (captain decides; HITL).
- Mature improve without audit request → integrate (not a parallel tree); replacing MkDocs/Docusaurus → integrate with it.
- **New feature request** → do **not** run full project from-zero; use plan/feature autopilot.
- **Silent vibe-proof or pstack auto-run** on every plan — one HITL propose only (modes §21–§22).

## Activation

Standalone or with coding skills (including **ArkGate** / `ark-*` when present). Suggest doc updates after significant architecture/product changes; after a gate pass, offer bridge sync/audit once. Ask before large narrative rewrites unless Intent is from-zero or audit-driven patch.
