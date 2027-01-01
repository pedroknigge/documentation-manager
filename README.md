# Documentation Manager

### Living knowledge for codebases — so agents and humans stop guessing.

<p align="center">
  <strong>v2.6.4</strong> · <a href="https://agentskills.io">Agent Skill</a> · MIT
</p>

<p align="center">
  <a href="#install"><img src="https://img.shields.io/badge/install-npx%20skills-111827?style=for-the-badge" alt="Install" /></a>
  <a href="./skills/documentation-manager/SKILL.md"><img src="https://img.shields.io/badge/skill-2.6.4-0ea5e9?style=for-the-badge" alt="Skill version" /></a>
  <a href="./LICENSE"><img src="https://img.shields.io/badge/license-MIT-10b981?style=for-the-badge" alt="License" /></a>
</p>

---

Your repo already has the truth in the **code**.  
What it usually lacks is a durable story of **what**, **why**, and **what’s next** — one that coding agents can trust without hallucinating endpoints that don’t exist.

**Documentation Manager** is an [Agent Skill](https://agentskills.io) that builds and maintains a living knowledge base next to your code. **On-demand** — not an always-on product.

<a id="north-star"></a>

> **Make knowledge enslavement inevitable for agents, with the human as captain.**

| | Why this shape |
|--|--|
| **Enslavement** | Claims stay bound to code and parent knowledge. Agents stop inventing architecture from vibes. |
| **Diff-first** | Audit and reconcile **reads** default to the **git change set**. The merge **CI gate** still parses the **whole** claims matrix (existing critical Contradicted cannot hide). |
| **Captain** | The skill **proposes**. It never overrides the layout you already evolved. No auto-commit. Conflicts go to you (HITL). |

Binding decision: [ADR-0002](./docs/adr/0002-knowledge-enslavement-captain.md). Audit procedure: [modes.md §6.0](./skills/documentation-manager/references/modes.md#60-change-set-diff-first). CI examples (whole-matrix gate): [`.github/workflows/docs-audit.yml`](./.github/workflows/docs-audit.yml) and an opt-in Vercel `buildCommand` ([vercel-ci.md](./skills/documentation-manager/references/vercel-ci.md)). `ci-surface.sh` reads either surface.

<a id="honest-stage"></a>

**Playbook vs motor (honest, ~30 seconds).** When you ask, agents follow **documented procedures**. Four **on-demand** loops on `audit-claims.sh` are real now — you run them; nothing watches the repo:

| Loop | Flag | What it does |
|------|------|--------------|
| Parse | `--list-claims` | Read `@claim` from the **git change set** |
| Persist | `--upsert-claims` | Write touched ids into the claims matrix |
| Record | `--record-haken` | Note hold / for-review on **Action** (escalate/break → you decide) |
| Cascade-recommend | `--cascade-recommend` | List children **already in the set** that need review when a parent was released |

Opt-in report (not a fifth enslavement loop): `--group-by provenance` groups the change set by explicit owner (TO-BE: frontmatter `owner:` / steward / CODEOWNERS) and git first/last buckets (AS-IS: `human` · `bot/agent` · `unknown`). **Never invents owner from git.** Orphans → propose `owner:` or archive. No write. See [modes.md §6.11](./skills/documentation-manager/references/modes.md#611-provenance-grouping-opt-in-report).

**Haken** is that parent/child test — a comment and a matrix note. It is **not** a database and **not** a daemon.

Still not a motor: walking the whole repo for children · a background enslavement engine · Orderfield/ArkGate ports · the LLM inventing the regime.

---

| Hub | Narrative | Plans | Features | Truth check |
|-----|-----------|-------|----------|-------------|
| `AGENTS.md` | vision · requirements · architecture · roadmap · ADRs | `docs/plans/<github-login>/<slug>/` | `docs/features/<slug>/` | optional `docs/audit/` claims matrix |

Whole project. Single module. Or a full rewrite in a sandbox — **without** torching the docs that already work.

Works with **Claude Code**, **Grok Build**, **Codex**, **Cursor**, **fx**, and any host that loads `SKILL.md` skills. On fx, invoke with `$documentation-manager`.

---

## Install

Paste this prompt into your coding agent first:

```text
Install the documentation-manager Agent Skill from https://github.com/pedroknigge/documentation-manager.

1. Prefer: npx skills add pedroknigge/documentation-manager -g -y
   For fx you may pass -a fx. npx and install.sh both write ~/.agents/skills, which fx reads.
2. If npx is unavailable: curl -fsSL https://raw.githubusercontent.com/pedroknigge/documentation-manager/main/install.sh | bash
3. Confirm SKILL.md exists at ~/.agents/skills/documentation-manager/SKILL.md
4. Do not also copy the same skill into ~/.fx/skills. Duplicate names make $documentation-manager load neither skill.
5. Invoke: $documentation-manager on fx; /documentation-manager on Claude Code, Grok Build, Codex, and Cursor.
6. fx reads AGENTS.md (global ~/.fx/AGENTS.md) and does not load a standalone CLAUDE.md.
7. Do not auto-commit or auto-push.
```

Then run the command for your platform.

**One command. Everything included** — since v2.6.0 the runtime CLI (`audit-claims.sh`, `ci-surface.sh`, `detect-stack.sh` and friends) lives **inside** the skill tree, so `npx` ships it. No wipe order to remember.

**macOS and Linux (Skills CLI)**

```bash
npx skills add pedroknigge/documentation-manager
```

**fx (Vercel, stable 0.0.21)** — macOS and Linux. fx reads `~/.agents/skills` and project `.agents/skills`. It does not read `~/.claude/skills` or other legacy host folders.

```bash
npx skills add pedroknigge/documentation-manager -g -y -a fx
# or the classic installer (always writes ~/.agents/skills):
curl -fsSL https://raw.githubusercontent.com/pedroknigge/documentation-manager/main/install.sh | bash
```

Invoke with `$documentation-manager`. Confirm with `fx doctor skills`.

Optional: the classic installer mirrors the same tree to extra agent homes (`~/.gemini/skills/`, plus `~/.gemini/config/skills/` and `~/.gemini/antigravity/skills/` when present, `~/.grok/skills/`, Codex pointer) and uninstalls cleanly. It is order-safe with npx. When `~/.fx` exists or `fx` is on PATH, the installer reports that fx will load the `~/.agents/skills` copy.

<details>
<summary><strong>More install options</strong></summary>

<br>

**Global (all agents on this machine)**

```bash
npx skills add pedroknigge/documentation-manager -g -y
```

**List skills in the package**

```bash
npx skills add pedroknigge/documentation-manager -l
```

**Classic installer** (extra agent homes / uninstall — order-safe with npx)

```bash
curl -fsSL https://raw.githubusercontent.com/pedroknigge/documentation-manager/main/install.sh | bash
```

Uninstall:

```bash
curl -fsSL https://raw.githubusercontent.com/pedroknigge/documentation-manager/main/install.sh | bash -s -- --uninstall
```

**From source**

```bash
git clone https://github.com/pedroknigge/documentation-manager.git
cd documentation-manager
./install.sh
./scripts/validate-skill.sh
```

</details>

**No auto-commit. No auto-push.** You stay captain of git.

<a id="try-this-prompt"></a>

## Try this prompt

```text
Use /documentation-manager in this repo (on fx: $documentation-manager).

1) Audit docs vs code (diff-first; full-tree only if the diff is useless).
2) AS-IS = what the code says. TO-BE = one living plan/claim per topic; mark the rest Superseded.
3) Update the claims matrix. Do not invent code. Do not auto-commit.
4) If you see stale narrative comments in the change set, report them; do not rewrite them.
5) At the end: what changed, what you left alone, and what needs my OK.
```

## How it writes (when you ask)

**Whole project:** `integrate` (index the docs that exist) · `audit` (diff-first claims matrix) · `from-zero` (full KB from code, old docs = hypothesis).
**Named feature:** `plan` → `docs/plans/<github-login>/<slug>/` · `feature` → `docs/features/<slug>/` · `promote` when implementation lands.

Before writing, it announces `Scope · Mode · Intent · Maturity · Out · Slug`. Default non-writes: no product-vision/requirements rewrite, no unrelated ADRs. **No auto-commit.**

| You say | It leans toward |
|---------|-----------------|
| “Bootstrap docs for this greenfield SaaS.” | bootstrap / from-zero |
| “Nueva feature: team invitations.” | **plan** → `docs/plans/<github-login>/team-invitations/` |
| “Documentá el módulo checkout.” | **feature pack** + hub link |
| “Promové el plan de team invitations.” | plan → `docs/features/…` |
| “We changed billing webhooks — sync the docs.” | surgical sync |
| “Audit docs vs code — do we still tell the truth?” | audit + claims matrix (**diff-first**) |
| “Full knowledge base under `test/`, don’t touch prod docs.” | from-zero · sandbox |
| “Gate passed — sync the docs.” | **ArkGate bridge** → scoped audit/sync |
| “Implementá team invitations” / “generá stubs” | plan/pack + **Implementation bridge** (stubs opt-in) |
| “This is a pnpm monorepo — index packages.” | **Monorepo hubs** → root map + package index |
| “Python / Go stack — don’t assume Node.” | **Polyglot** stack detection + layout tables |
| “Add docs/team owners for this module.” | **Team governance** (optional OWNERS + notes) |

## What lands in your tree

```text
project-root/
├── AGENTS.md                 ← single hub for humans + agents
└── docs/
    ├── product-vision.md · requirements.md · architecture.md · roadmap.md
    ├── audit/claims-matrix.md
    ├── plans/<github-login>/<slug>/README.md
    ├── features/<slug>/README.md
    ├── team/                 ← optional: OWNERS + approval notes
    ├── ops/go-nogo.md        ← optional: Gate A/B trail
    └── decisions/            ← ADRs
```

Monorepos: the root hub stays a **map + package index**; packages may have their own hub/docs. Sandbox runs can mirror this under `test/` and stay **non-SSOT** until promoted.

## Pair with

| Companion | Boundary | Procedure |
|-----------|----------|-----------|
| **ArkGate** | Code contract vs narrative truth. Detect `ark.config.json`, then offer one scoped docs pass after a gate. | [arkgate-bridge.md](./skills/documentation-manager/references/arkgate-bridge.md) |
| **vibe-proof-auditor** | Production-readiness audit vs docs ownership. One HITL offer in plan mode; never auto-runs. | [vibe-proof-bridge.md](./skills/documentation-manager/references/vibe-proof-bridge.md) |
| **pstack** | Design stack vs docs ownership. Always applies the portable bake; one HITL offer when the plugin is present. | [pstack-bridge.md](./skills/documentation-manager/references/pstack-bridge.md) |

## This repository

This is the **skill package**, not a product app that consumes the skill. Behavior lives in `skills/documentation-manager/`; runtime scripts ship with it; `scripts/` is maintainer-only.

```bash
./scripts/validate-skill.sh
./scripts/test-skill-hardening.sh
./scripts/install-smoke.sh
python3 scripts/bench-gate.py --runtime   # wall / CPU / peak RSS of the gate
```

Publishing → [PUBLISH.md](./PUBLISH.md) · Behavior → [SKILL.md](./skills/documentation-manager/SKILL.md) · Site → <https://pedroknigge.github.io/documentation-manager/> (`site/`, published by `.github/workflows/pages.yml`)

> **Code owns *how* and whether a claim is true. Docs own *what*, *why*, and *what’s next* — and never override the code.**

## History

[CHANGELOG](./CHANGELOG.md) · [shipped packs](./AGENTS.md#features-shipped-skill-behavior) · [roadmap](./docs/roadmap.md) · [plans](./docs/plans/) · [adoption](./docs/adoption-matrix.md) · [anonymous dogfood stats](./docs/sales-stats.json)

Upgrade with `npx skills add` (or re-run `./install.sh` for extra agent homes). One source: the skill tree ships its own `scripts/`.

---

<p align="center">
  <strong>Stop documenting for the archive.</strong><br />
  Start documenting for the agents that ship with you.
</p>

<p align="center">
  <a href="#install">Install</a> ·
  <a href="#try-this-prompt">Try this prompt</a> ·
  <a href="#north-star">North star</a> ·
  <a href="#honest-stage">Honest stage</a> ·
  <a href="./docs/adr/0002-knowledge-enslavement-captain.md">ADR-0002</a> ·
  <a href="./skills/documentation-manager/SKILL.md">Skill source</a> ·
  <a href="./LICENSE">MIT License</a>
</p>
