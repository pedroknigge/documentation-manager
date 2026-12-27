# Mode procedures

Load after Step 0 for the active mode. **Global invariants live in `SKILL.md` (Core invariants): code wins, diff-first, Missing stays Missing, no greenwash, HITL as captain, no auto-commit, never invent facts.** This file only adds mode-specific steps; each section states only what is unique to it.

## 0. Intent selection (v1.2)

**Intent** drives writing policy (Mode is orthogonal):

| Intent | Default Mode | Writing policy |
|--------|--------------|----------------|
| **integrate** | adopt | Improve/index existing; **adopt evolved layout**; no parallel SSOT rewrite when mature |
| **audit** | audit | Read-only reconciliation matrix; optional follow-on Intent |
| **from-zero** | bootstrap or adopt-full | Full knowledge base from **code**; old docs = hypothesis only |
| **production-harden** | sync + scoped audit | **DoD overlay** (not a fourth write-policy). Domain-changing PRs update claims/matrix; do not drop §2 / invent §20 Sí. See [§17](#17-production-harden-dod). |

### 0.1 Infer Intent from phrases

| Phrase pattern | Intent | Out |
|----------------|--------|-----|
| "toda nueva", "de cero", "generá toda la documentación" | from-zero | root unless path given |
| "en test/", "sandbox", "sin tocar docs productivos" | from-zero (or integrate if only index) | **sandbox:path** |
| "mejorar docs", "ordenar", "integrar hub" | integrate | root |
| "auditar", "docs vs code", "¿las docs mienten?" | audit | root (matrix may live under `docs/audit/` or sandbox) |
| "provenance", "group-by owner" | audit + [§6.11](#611-provenance-grouping-opt-in-report) opt-in | root (change set only) |
| "audit then fix" / "auditar y corregir" | audit → then integrate or selective patch | root |
| "production-harden", "no volver a prototipo" | **production-harden** | root (change set only) |

Docs exist + unclear intent → **ask once**: integrate | audit | from-zero. Do not add production-harden to that fork.

### 0.2 Pipeline order

```text
Detect stack (Polyglot stack detection — skill-discovery.md)
  → Detect monorepo (Monorepo hubs — skill-discovery.md) / package index
  → Discover CODE surfaces first (inventory table for that stack; per package if monorepo)
  → if Intent=audit OR (docs exist AND drift suspected): Audit pass (diff-first — §6.0)
  → execute Intent write policy
```

<a id="03-stack-detection-polyglot-mvp--v21"></a>
### 0.3 Stack detection (polyglot MVP · v2.1)

Before inventory on from-zero / integrate / audit:

1. Run **Polyglot stack detection** in [skill-discovery.md](skill-discovery.md) (signals: `package.json`, `pyproject.toml`, `go.mod`, `go.work`, `Cargo.toml`, Gradle/Maven builds) or `./scripts/detect-stack.sh <root>`. Cargo-primary + secondary Node → **`unknown`** (rust is not an MVP token); a tooling `package.json` never wins. Root `go.work` = the `go` token. A Gradle/Maven root is not a token: stdout stays **`unknown`** with a stderr gap naming `gradle`/`maven`; never invent `jvm`. Those roots skip the nested-manifest probe.
2. Record tokens: `node-ts` | `python` | `go` | `unknown`. Two+ primaries → announce **`Stack: mixed`** and inventory each.
3. Use **Inventory by stack** + **Docs layout guidance by stack** from that reference — do not default to Node/TS paths.

### 0.4 Monorepo hubs (v2.2 Slice B)

On from-zero / integrate / adopt / audit with multi-package signals:

1. Run **Monorepo hubs** in [skill-discovery.md](skill-discovery.md) (signals: `pnpm-workspace.yaml`, `package.json` workspaces, `go.work`, Gradle `include`, Maven `<modules>`, multi-`pyproject`/multi-`go.mod`, `packages/*`) or `./scripts/detect-packages.sh <root>`.
2. Monorepo → root hub as **map** + **Package index** (not a narrative dump).
3. **Multi-package coverage** — one row per package; undocumented packages = **gap**.
4. **Default package non-writes** — indexing the root never rewrites mature package docs (§2.2b).
5. Announce `Monorepo: yes|no | packages: <n>`.

---

## 1. Bootstrap (project)

**When:** No hub and no meaningful `docs/`, greenfield, or Intent **from-zero** on thin/empty docs (see also §7).

1. Say you will build a living, interlinked documentation system. Ask (tight batch; skip the interview on brownfield from-zero when code suffices): problem, users, elevator pitch; MVP vs later; stack/constraints; hard decisions.
2. Create **hub first** (`AGENTS.md` preferred), then the core set: `docs/product-vision.md` (product outcomes + the [§16](#16-product-domain-minimo) Mínimo pack; never invent product facts — ask, mark Inferred from code, or gap), `docs/requirements.md` (RF-IDs + evidence), `docs/architecture.md`, `docs/roadmap.md`, `docs/decisions/` ADRs. Supporting docs only if needed.
3. Cross-link; Mermaid only when valuable. Present file list. No auto-commit. **Anti-bloat:** no empty feature folders.

### Narrative separation

| Doc | Owns |
|-----|------|
| product-vision | Problem, users, JTBD, promise — plus the [§16](#16-product-domain-minimo) pack (or one linked authority each) |
| requirements / NFR / hub | Process, ownership, gates |
| architecture | Technical form, boundaries |

---

## 2. Adopt (project)

**When:** Code exists; docs missing, incomplete, drifted, or Intent **integrate**. The recommended tree is a **proposal**: an evolved `docs/` or hub wins — adopt it, never force templates over the captain ([ADR-0002](../../../docs/adr/0002-knowledge-enslavement-captain.md)). Reshape → HITL.

### 2.0 Detect doc maturity

| Signal | Weight |
|--------|--------|
| Hub / rich `CLAUDE.md` with hard rules | high |
| `docs/` with index + architecture or modules | high |
| Existing ADRs | high |
| Module/feature docs | medium |
| Only thin README (case-insensitive: `README.md`/`Readme.md`) | low |

thin → **adopt-full** (create/complete core set from code). mixed/mature → **adopt-integrate** (index + gaps; no parallel tree). Intent from-zero → do **not** force adopt-integrate; use §7 (often sandbox).

### 2.1 Explore

1. Stack detection (§0.3) · monorepo detection (§0.4).
2. Tree, case-insensitive README, manifests for the detected stack(s). Optional: `./scripts/survey-docs.sh --readme <root>` (**Cold-start survey heuristics**).
3. **Code surfaces first** via the **Inventory by stack** table; per package when monorepo.
4. Existing docs/authorities: **adopt diverged names** — including flat CapCase `docs/*.md`; do not rename into the template tree; no root-index-only rewrites of mature package docs.
5. Optional quick audit sample if claims look stale. Cold-start claim universe: `docs/` + root markdown + `.github`; **exclude** `examples/**` unless opted in (`survey-docs.sh --claim-scope`).

### 2.2 Adopt-full (thin)

1. Infer architecture, capabilities, tacit decisions; targeted questions only.
2. Core set + hub from the proposed layout; ADRs `Accepted — inferred from code`.
3. **Coverage matrix required**.
4. **§2 Mínimo** ([§16](#16-product-domain-minimo)): propose the closed pack (Confirmed/Inferred/gap). **Sólido states/transitions** ([§18](#18-solido-statestransitions)): propose a short table or link for core entities.
5. Atomic feature packs for key domains. Summarize inferred vs confirmed.

### 2.2b Monorepo package non-writes (integrate)

Root map / package index work **never** writes: package `product-vision`/requirements/architecture rewrites; package ADRs renumbered or forked into root; full feature packs per package "because monorepo"; invented ModuleIds/endpoints for gap packages. Allowed: root **Package index**, coverage **gap** rows, links to existing package docs, one new package hub if the user scoped it.

### 2.3 Adopt-integrate (mature / mixed) — Intent integrate

1. Detect the evolved layout (hub path, `docs/` shape, authorities); **adopt it** — tempted to reshape → HITL.
2. Inventory authorities; do not re-create product-vision/requirements/architecture/ADRs unless empty or asked. Hub: extend existing; second hub only as index.
3. Write only: coverage matrix, entry feature packs, net-new ADRs (same numbering), thin gaps — into the evolved tree.
4. Prefer a claims audit first if the user mentioned drift. **Team governance** (§11) only if asked. **§2 Mínimo**: map onto the evolved product-domain home + gap notes. **Sólido**: map onto the evolved home + gap notes.
5. Summary: authorities, created, non-writes, layout: adopted, gaps, §2/Sólido mapped, promotion if sandbox.

### 2.4 Output location (sandbox)

Default: project docs root. **Sandbox** when asked (`test/`, `docs-sandbox/`) or from-zero with a path. Rules: banner "not productive SSOT"; links to productive docs must resolve; no parallel renumbered ADR series (link; net-new only; from-zero may create the full core set inside the sandbox); summary includes the **Promotion plan**.

### 2.5 ADR placement

1. Detect scheme (`0001-…`, `ADR-001-…`) in **real ADR homes** only: `docs/adr/`, `docs/adrs/`, `docs/decisions/`, `docs/architecture/decisions/`, `adr/`, `.adr/`, root `ADR-<n>-*.md`. Optional: `./scripts/survey-docs.sh --adrs <root>`.
2. Do **not** glob `*adr*` (false positive: `TableHeadRenderer.tsx`); source files are never ADRs.
3. Continue the scheme; no parallel series for the same decision; existing decision → link only; net-new only when filing new decisions.

### 2.6 Snapshots (anti-rot)

No hardcoded table/route/endpoint counts. `api.md` / `data-model.md` = conventions + invariants + discovery, not inventories.

---

## 3. Feature autopilot + Plan (v1.3 → v2 / skill v1.5)

**Goal:** the user names a feature in plain language; the skill picks **plan vs feature pack**, writes the right files, and never requires the user to list non-writes. Optional **Implementation bridge** (placement + stubs **opt-in** only) — see [implementation-bridge.md](implementation-bridge.md).

### 3.0 Detect “new feature” phrases

Treat as feature-scoped work (not project bootstrap). "nueva feature X" / "documentá X" → autopilot. "quiero agregar X" / "plan for X" / "epic X" → prefer plan if no code. "documentá lo que hay en src/X" → feature pack. "promové el plan de X" → **Promote plan** (§3.6). "implementá X" / "generá stubs" → Stage A + bridge (§3.8). "spike X" / "redesign X" → autopilot + Kind. "close gaps" / "listo para prod" / "vibe-proof" **while already in plan** → plan + vibe-proof **mandate** ([§21](#21-vibe-proof-auditor-bridge)). "pstack" / "/architect" **while already in plan** → plan + pstack HITL ([§22](#22-pstack-plan-bridge)); bake always. **Never** escalate a named surface to project Intent.

### 3.1 Autopilot decision (plan vs pack)

```text
User names a surface
  → discover code for that name (paths, ModuleId, package, routes)
  → classify Kind (§3.1b)
  → IF plan/epic/spike language OR no meaningful code → Mode: plan → docs/plans/<github-login>/<slug>/ (§20)
  → ELSE IF code exists (or pack to refresh) → Mode: feature → docs/features/<slug>/
  → ELSE ambiguous name → ask ONCE: "plan (no code yet) or document existing code?"
  → implement/stubs language → §3.8 after Stage A; else one-line bridge hint in summary
```

| Signal | Mode | Out path |
|--------|------|----------|
| No code / plan / epic / spike | **plan** | `docs/plans/<github-login>/<slug>/README.md` ([§20](#20-plans-layout)) |
| Code path or ModuleId found | **feature** | `docs/features/<slug>/README.md` |
| Redesign of existing surface | **plan** (link current pack) or feature refresh | plan owns migration intent until code moves |
| Audit only on a surface | **audit** (scoped) | claims only |
| Implement / stubs opt-in | plan or feature **+** bridge | docs first; code only if opted in |

**Slug:** kebab-case; one slug ≈ one ModuleId / bounded context. Many ModuleIds → cluster index + children (feature) or epic plan + child plans.

### 3.1b Kind refinement (v2)

| Kind | Signals | Behavior |
|------|---------|----------|
| **new feature** | default | Full plan or pack MVP |
| **spike** | "spike", "timebox", "prove" | Thin plan; Open questions heavy; bridge placement-only unless stubs insisted |
| **epic** | "epic", multi-team, many ModuleIds | Parent plan + child slugs; forbid one mega-pack |
| **redesign** | "redesign", "replace", "migrate" | Plan links existing pack; statuses may be Dual/Partial after code |

Set `Kind:` on the plan template; do not ask if obvious.

### 3.2 Always-on non-writes (feature & plan)

Unless explicitly asked, never write/rewrite: project `product-vision.md`, `docs/requirements.md`, existing ADRs (except one **new** ADR when a decision is locked), unrelated feature packs, full project bootstrap. **Allowed writes:** plan folder or feature pack; hub link/nav; one coverage row; optional roadmap bullet; optional single new ADR; hybrid minimal hub. Announce non-writes in the summary.

### 3.3 Mode: plan

1. Infer name, slug, **Kind** (§3.1b), problem (user text + issue/PR link). Search code lightly — if something exists, note it and offer a pack or dual-link.
2. Write [plan-template.md](plan-template.md) → `docs/plans/<github-login>/<slug>/README.md` ([§20](#20-plans-layout); adopt existing flat trees — no force-migrate).
3. Fill what is known so [§19](#19-cold-agent-readable) is recoverable from the file alone; **Open questions** for the rest — do not invent APIs or product intent. Status: `Planned` (or `In progress`).
4. Wire hub (Plans section) + one roadmap bullet if `docs/roadmap.md` exists. If implement/stubs opt-in → §3.8.
5. **Vibe-proof bridge** ([§21](#21-vibe-proof-auditor-bridge)): gates pass → one vibe-proof HITL propose (or mandate call). **Pstack bake + HITL** ([§22](#22-pstack-plan-bridge)): bake always; sibling present → one pstack HITL propose. Announce both.
6. Summary: path, non-writes, open questions, Kind, promote path, **Cold-agent readable**. **Anti-bloat:** no empty `design.md`; no product-vision suite.

### 3.4 Mode: feature (code-backed pack)

1. **Feature sizing:** one ModuleId/package/route family per slug; cluster → [feature-cluster-template.md](feature-cluster-template.md) + children. Anti-pattern: one README owning three ModuleIds.
2. Scope code (entry points, routes, permissions, tests); write [feature-readme-template.md](feature-readme-template.md) with status taxonomy + **Canonical authority** table; apply [§19](#19-cold-agent-readable).
3. Status from code ([status-taxonomy.md](status-taxonomy.md)); planned stubs stay `Planned`/`In progress` — never Real.
4. Link an existing plan at `docs/plans/<github-login>/<slug>/` under Related; do not duplicate it. Wire hub + coverage row.
5. Audit Intent on a feature: claims ∩ §6.0 change set; no feature-tree walk; no module-doc rewrite unless asked.

### 3.5 Ask policy (v1.3 — minimal)

Name missing → ask once. Multi-module dump → propose split once. Plan vs pack ambiguous after search → ask once. Everything else → **proceed** with defaults; list assumptions in Open questions. Never ask the user to specify non-writes or folder layout for a single named feature.

### 3.6 Promote plan → feature pack

**When:** "promové el plan", "X ya está en código", implementation started. Full checklist: [implementation-bridge.md](implementation-bridge.md). Short form:

1. Read the plan + **code inventory** (**code wins**). Create/update `docs/features/<slug>/` from **code** + plan acceptance criteria (not stubs alone); apply [§19](#19-cold-agent-readable) — the pack recovers the plan's intent or names the regime change.
2. Supersede or trim bridge stub inventory that diverged. Plan status → `Shipped`/`Superseded` + link to pack.
3. Hub: feature link primary; **archive-on-finish** ([§20.3](#203-archive-on-finish)). Coverage row → documented. Optional scoped audit on new claims. Never drop success/non-goals/next actions into chat-only notes.

### 3.7 Layout (plans)

New writes ([§20](#20-plans-layout)); no force-migrate of existing `docs/plans/<slug>/` trees without HITL.

```text
docs/plans/<github-login>/<slug>/README.md   # plan index (template)
docs/plans/<github-login>/<slug>/<companion>.md
docs/plans/<github-login>/_archive/<slug>/   # finished home
docs/features/<slug>/README.md               # implementation pack (after promote)
```

### 3.8 Implementation bridge (v2 — Stage B, opt-in)

**When:** user asks to implement / scaffold / generate stubs, **after** Stage A. Load [implementation-bridge.md](implementation-bridge.md): placement table (Ark layers if detected, else repo conventions; mark hypothesis), engineering checklist from acceptance criteria. **Stubs:** write product code only if opted in; status stays Planned/In progress — never Real from stubs alone. Default non-writes still apply; the bridge does not unlock full-repo codegen. Announce `Implementation bridge: on` + code files touched.

---

## 4. Sync

**When:** Code changed; docs should follow.

1. Change set (`git diff` / description) — §6.0 rules.
2. Blast radius: project docs, features, coverage rows, ADRs. Edit only impacted files; prefer Superseded ADR notes over deletion; flag debt without inventing pages.
3. Narrative comments on files in the set → [§6.10](#610-narrative-comments-report-first) (**report** via [§6.9](#69-recommend-review-human-vs-agent)); never auto-edit; never a full-tree comment pass.
4. Many Contradicted claims → suggest audit (still diff-first on that set).

---

## 5. Roadmap

**When:** Plan release / epic / refresh. Read hub, roadmap, architecture, features/ADRs, **and `docs/plans/`**; clarify goals, MVP, dependencies. Write at epic level; link **plans** for net-new work instead of bloating roadmap prose. Net-new ADRs if decisions lock; update hub status.

---

## 6. Audit (project or feature)

**When:** Mode/Intent **audit**, or before integrate when drift is suspected. **Goal:** structural reconciliation of doc claims against **code as source of truth** — not NLP of every sentence. **Default scope: diff-first** ([ADR-0002](../../../docs/adr/0002-knowledge-enslavement-captain.md)). Everything in §6 stays on the change set; no engine walks the tree.

### 6.0 Change set (diff-first)

1. Resolve paths (first that applies): user-named range/PR/`--base` → `git diff --name-only <base>...HEAD`; else dirty worktree/untracked → `git diff --name-only HEAD` + `git ls-files --others --exclude-standard`; same rules via `./scripts/audit-claims.sh --list-changed [--base REF] [ROOT]`. Change-set helpers (not the gate): `--list-claims` (parse `@claim` breadcrumbs in that set; malformed → HITL stderr + exit 1; valid siblings still printed), `--upsert-claims` (matrix SSOT write-back; HITL if supersede unclear; not date-wins), `--record-haken` (§6.7 verdicts; never into Verdict), `--cascade-recommend` (read-only §6.9 list; valid recommends still printed with malformed → HITL exit 1), `--group-by provenance` ([§6.11](#611-provenance-grouping-opt-in-report)). `./scripts/…` resolves the **installed skill** scripts first ([skill-discovery.md](skill-discovery.md) — Skill-runtime scripts).
2. Empty set, not a git repo, or unclear base → **HITL** (ask once: base, file list, or full-tree opt-in). `--base` must be a commit this clone can see; otherwise omit `--base` or fetch deeper — **do not** fall back to reading the tree.
3. **Valid-but-huge (docs-universe escape):** base resolved but the set is too large to inventory in this pass → **announce** `Audit-scope: docs-universe (change set unusable) | files: <n> | commits: <n> | base: <ref> | universe: <hub-docs|sandbox:path> | reason: huge`; **remeasure** counts this session (`git diff --name-only <base>...HEAD | wc -l` · `git rev-list --count <base>..HEAD`); constrain §6.1–§6.11 to the **docs universe** (hub + `docs/` or sandbox; prefer the named-base diff ∩ those paths); never treat as `full-tree`; HITL optional — if the captain is silent, proceed on the announced universe.
4. Inventory (§6.1) + claims (§6.2) only on those paths (+ specific `anchor.path` a changed doc cites). Full-tree/cold-start opt-in: universe = `docs/` + root markdown + `.github`; **exclude** `examples/**` unless opted in ([skill-discovery.md](skill-discovery.md) Cold-start survey heuristics).
5. Named feature + change set → intersect; empty intersection → HITL, not a feature walk. Cascade / reconcile / narrative-comment / provenance triggers apply from the set only ([§6.7](#67-cascade-verdicts-haken) / [§6.8](#68-reconcile-classification-plansmds) / [§6.10](#610-narrative-comments-report-first) / [§6.11](#611-provenance-grouping-opt-in-report)) — never by grepping the repo.
6. **§2 Mínimo / Sólido presence** ([§16.5](#165-audit-presence) / [§18.4](#184-audit-presence)) only when a product-domain doc is already in the path list or announced universe — no tree walk to find vision.

Announce: `Audit-scope: diff-first | files: <n> | base: <HEAD|ref|n/a>` (or docs-universe / full-tree variants; `Provenance: grouped | orphans: <n>` when asked). **Anti-snapshot:** any count written into docs carries its remeasure command beside it, or is omitted — never inherited from a prior session.

### 6.1 Code inventory (change set only)

The §6.0 path list **is** the inventory universe. Detect stack (§0.3) from root manifests already in hand; classify **only changed files** with the **Inventory by stack** table ([skill-discovery.md](skill-discovery.md)); summarize common kinds (packages/apps, ModuleIds/flags, entry/CLI, feature modules, HTTP routes **only if code exists**, UI surfaces, data layer, kernels/jobs, tests). Do not hardcode giant endpoint tables into permanent docs; do not invent framework surfaces for an unevidenced stack.

### 6.2 Claim extraction (structural)

From changed docs in the set (+ existing matrix rows whose `anchor.path` is in the set): path references, module/feature names and status (`Real`, `Dual`, "shipped"), named tables/schemas (existence, not counts), central library/pattern uses, ADR decisions implying structure. Skip opinion, future hopes without paths, marketing fluff.

### 6.3 Verdicts

| Verdict | Meaning |
|---------|---------|
| **OK** | Claim matches code evidence |
| **Partial** | Something exists but incomplete vs claim |
| **Missing** | Claimed artifact not found in code |
| **Contradicted** | Code shows the opposite or incompatible design |
| **Unverifiable** | Not structural; leave open or ask human |

**Code wins:** Contradicted/Missing → trust code, mark doc debt; never change code to match docs in this skill.

### 6.4 Write the matrix

Use [audit-template.md](audit-template.md) (**living claims v0**): `docs/audit/claims-matrix.md` (or sandbox). Include summary + severity counts + top Contradicted/Missing + recommended next Intent. Per claim set: `anchor.path` (+ optional symbol/hash), **severity** `critical|normal` (omit → normal). Verdict enum unchanged. Full wire: [living-claims.md](living-claims.md) · [ADR-0001](../../../docs/adr/0001-living-claims-wire-format.md).

### 6.5 Standalone vs follow-on

Standalone → stop after matrix + summary. Follow-on integrate → patch only prioritized Contradicted/Missing + coverage matrix. Selective rewrite → only failed-claim docs. from-zero → full KB (usually sandbox), old docs as hypothesis. Never auto-start from-zero after audit without user Intent.

### 6.6 Living claims + local CI (pointer)

Dashboard truth score is **advisory**; the **local air-gapped `audit-claims.sh` CI gate** (fail on critical Contradicted, whole matrix — do not hide existing criticals) is the gate; helpers listed in §6.0 are not the gate. Procedure: [§13](#13-living-claims--ci-structural-audit-v25) + [living-claims.md](living-claims.md).

### 6.7 Cascade verdicts (Haken)

**Closed vocabulary** (not §6.3 verdicts, not breadcrumb `status=`): **hold** (child still enslaved, `s≈f(q)`) · **escalate** (no longer enslaved) · **break** (parent insufficient as order parameter) · **for-review** (parent released; mark children downward for review).

**Versklavungsprinzip test:** from the §6.0 set only — a changed breadcrumb with `parent=`, or a changed `id` named as `parent` on a changed breadcrumb. Does `s≈f(q)` still hold for that child vs its parent? Yes → hold; No → escalate/break; parent released → for-review children **in the set**; children outside the set → recommend review only ([§6.9](#69-recommend-review-human-vs-agent); do not search). Ambiguous `s≈f(q)` or escalate-vs-break tie → **HITL**. Do not pick a token to look decisive.

**Recorder:** `--record-haken` applies this test on the set and writes a captain-visible trace to matrix **Action** (`haken=<token> parent=<id> evidence=<path:line>`) or a **Haken** column if the header exists — **never** into §6.3 Verdict. Existing Action token that disagrees → HITL (captain supersedes; not date-wins). **Lister:** `--cascade-recommend` lists for-review recommends for children already in the set ([§6.9](#69-recommend-review-human-vs-agent) block, evidence pointers; read-only). **Non-goals:** graph walker, repo-wide child grep, new tokens, new breadcrumb keys.

### 6.8 Reconcile classification (plans/MDs)

**Closed classes** (not §6.3 verdicts, not §6.7 cascade tokens): **evolution** (same regime; patch the living SSOT) · **regime change** (new order; mark the old **Superseded**; one living SSOT remains) · **orphan** (no living authority; propose a home or HITL) · **contradiction** (two living truths on one topic; **forbidden to leave living**; propose which is Superseded). **No living contradictions.**

#### Who wins (AS-IS vs TO-BE)

Name the **reconcile plane** first. Raw date-wins / mtime auto-win is forbidden on both planes; date is evidence for which TO-BE regime is current, not a winner.

| Plane | What it is | Who wins |
|-------|------------|----------|
| **AS-IS** | Facts about the live system | **Code** (and matrix claims anchored to code); fighting docs → Contradicted/Partial |
| **TO-BE** | Intent / future plans | **One living SSOT per topic**; among many evolved plans keep one living, mark others Superseded |

Domain invariants (sentences the code must preserve) encode as `@claim` + matrix — cookbook: [living-claims.md § Domain invariants](living-claims.md#domain-invariants-dual-plane-cookbook). No third plane. "Latest wins" for TO-BE = the latest living **regime** after classification, not touched-yesterday.

**Apply:** trigger from the §6.0 pointer (or when this session writes a plan/MD on an existing topic) → propose one class (tool proposes; captain decides; tie/unclear → HITL) → apply the plane winner (AS-IS via [§6.3](#63-verdicts); TO-BE via supersede marking) → regime change/contradiction: mark the loser **Superseded by**, never delete durable knowledge, never keep both living → evolution: edit the living SSOT, do not promote the draft → orphan: propose one home, no second SSOT → needs eyes → [§6.9](#69-recommend-review-human-vs-agent). Living TO-BE SSOT must stay [§19](#19-cold-agent-readable); chat-only/dual-reading living plans → orphan or HITL. **Non-goals:** date-wins rules, auto-merge/reconcile engine, graph walker, new class tokens.

### 6.9 Recommend review (human vs agent)

**Procedure only** — recommend that someone look; never auto-assign, notify, or merge. Emit only when cascade / reconcile / audit / comment reports already surfaced something needing eyes (not for hold/OK/clean evolution).

**Audience (closed)** — **human**: HITL required; superseding a living SSOT / layout / developer decision (`escalate`, `break`, `regime change`, `contradiction`, `orphan` home); `Unverifiable`; `critical` + `Contradicted`; children **not** in the change set (only the captain may expand the set); class unclear → human (captain-first). **agent**: mechanical follow-up on paths **already in the set** with a closed-set class already proposed — for-review children in the set; clear evolution not yet patched; normal-severity Partial/Missing/Contradicted; obvious stale/redundant/snapshot/fact-vs-changed-symbol reports. No third audience; no auto-assign.

**Block:**

```text
Recommend review: <human|agent>
Trigger: <cascade|reconcile|audit|comment>
Class: <§6.7 verdict | §6.8 class | §6.3 verdict | §6.10 class>
Pointers: <paths in the change set> · <path:line for §6.10> · <claim id(s)> · <parent= if visible>
Ask: <one question if human / HITL; else the mechanical next step>
```

Human + HITL → stop and wait. Agent → continue on those pointers only. **Non-goals:** review engine, auto-assign, notifications, auto-merge, reviewer roster, new CLI.

### 6.10 Narrative comments (report-first)

**Report-only** — never auto-edit, auto-delete (no `auto-delete` engine), or insert matrix rows for free prose. Scope: non-`@claim` prose in **changed files only** (JSDoc, block comments, AI TODOs asserting facts); `@claim` breadcrumbs stay in [living-claims.md § Code breadcrumbs](living-claims.md#code-breadcrumbs-comment-mirror); do not grep the tree for comments.

**Policy:** durable fact/contract → recommend promoting to `@claim` + matrix (do not invent the row). Local unverified "why" may stay unless it asserts a fact about changed code. Narrative the adjacent code already says → flag **redundant**. Snapshot counts/version stamps → flag **snapshot** (same anti-snapshot rule). Closed classes: **stale** (comment no longer matches current code), **redundant**, **snapshot**, **fact-vs-changed-symbol** (adjacent symbol changed in the set and the comment asserts a fact). Do not flag every comment; unclear class → HITL.

**Output:** one [§6.9](#69-recommend-review-human-vs-agent) block per candidate (`Trigger: comment`, pointers `path:line` + class; report a delete/fix — this session still does not auto-edit). **Non-goals:** auto-edit campaigns, full-tree scans, CI on comments, second SSOT.

### 6.11 Provenance grouping (opt-in report)

**Report-only** via `--group-by provenance` — never a second truth-owner regime, never a write. **TO-BE owner** (first explicit hit): frontmatter `owner:` → claim steward → CODEOWNERS. **AS-IS git buckets** (`human` · `bot/agent` · `unknown` — not raw email alone; empty/untracked → unknown): **never invent owner** from git, never copy git identity into `owner:`.

Per path: `provenance path=<p> owner=<name|-> owner_src=<frontmatter|steward|codeowners|-> first=<bucket> last=<bucket> action=<keep|propose-owner-or-archive>`. Orphans (no owner) → propose `owner:` or archive; captain decides; no write. Matrix **Missing** stays unchanged. Announce `Provenance: grouped | orphans: <n>`. **Non-goals:** auto-write of `owner:`, full-tree author census, CODEOWNERS enforcement, CI gate on missing owner.

---

## 7. From-zero

**When:** Intent **from-zero** — full knowledge base, not an integrate pass.

1. **Stack detection first** (§0.3) → monorepo detection (§0.4) → code inventory (§6.1 tables) with **Inventory by stack** / **Docs layout guidance by stack** — not Node-only defaults on Python/Go.
2. Existing productive docs = **hypothesis**: sample for vocabulary, verify every structural claim reused.
3. Full core set (hub + vision/requirements/architecture/roadmap/ADRs) + **Coverage matrix** + atomic features for major surfaces (feature boundaries from the stack table). Monorepo: root hub = map + Package index first; package KBs only in-scope or sandbox.
4. **Team governance** (§11): include `docs/team/` only when owners are known; never invent people; otherwise gap/TBD. **§2 Mínimo**: propose the pack ([§16](#16-product-domain-minimo)). **Sólido**: propose the table ([§18](#18-solido-statestransitions)).
5. User named a folder → `Out: sandbox:path` + banners + promotion plan. Root from-zero on a mature monorepo with productive SSOT → confirm overwrite once.
6. Optional: audit matrix against *old* docs as appendix. Hub/`docs/` shape is stack-shared; only inventory vocabulary changes.

### 7.2 Difference from adopt-integrate

| | integrate | from-zero |
|--|-----------|-----------|
| Mature parallel tree at root | forbidden | only with explicit overwrite confirm |
| Evolved layout | **adopt** | may propose the default tree (sandbox / confirm overwrite) |
| Sandbox full tree | rare | **first-class** |
| Old module docs | authority (link) | hypothesis |
| Goal | index + gaps | complete agent-ready KB |

---

## 8. Requirements conventions

RF-IDs + **evidence** column; traceability to feature pack / module doc when present; RF without either → **Doc debt**; adopt-integrate skips full requirements if authorities already encode them.

---

## 9. ArkGate bridge (v1.4)

**When:** ArkGate signals present or the user just ran a gate/ark skill. Full procedure: [arkgate-bridge.md](arkgate-bridge.md). No signal → **no-op**.

### 9.1 Detect (opt-in)

| Signal | Example |
|--------|---------|
| Config | `ark.config.json` |
| Tooling | `ark-check` in scripts / lockfile |
| Artifacts | `.ark/reports/`, `ark-report.html` |
| Skills | host `ark-*` / `/ark-check` / `/ark-loop` / `/ark-adopt` |
| Session | "gate passed", residual violations |

### 9.2 Post-gate sync / audit

1. Read gate outcome + optional `.ark/reports/latest.json` (sensor only). **Pass** + docs → scoped **sync** (blast radius = changed surfaces ∩ layers).
2. **Residual violations** → claims matrix Contradicted/Partial; never rewrite narrative to excuse broken architecture — code/contract first via Ark.
3. Announce before write; default non-writes include app source + `ark.config.json`; map violations/surfaces → coverage gaps or claim rows (no invented endpoints). Announce `ArkGate: detected | bridge: post-gate-sync | audit-enrich` when active.

### 9.3 Inventory enrich

Ark detected during adopt/audit → extend the code inventory with layer names/globs and intent prefixes from config; no hardcoded violation counts (anti-snapshot).

---

## 10. Knowledge dashboard (v1.6)

**When:** user asks for a docs dashboard / HTML report, or offer once after audit. Ensure `docs/features/`, `docs/plans/`, optional matrix exist as they are — never invent packs to fill the UI. Run `./scripts/generate-docs-dashboard.sh [root] [out]` (default `docs/audit/generated/dashboard.html`); prefer gitignored output; announce path; open browser only if asked. HTML is a **view**; markdown + code remain authority. Full rules: [knowledge-dashboard.md](knowledge-dashboard.md).

---

## 11. Team governance (v2.3 Slice C)

**When:** user asks for owners / team / governance / approval notes; or from-zero when ownership is known. Full procedure: [team-governance.md](team-governance.md).

1. `docs/team/` missing + team work in scope → **create** from [team-owners-template.md](team-owners-template.md) (+ [team-approval-notes-template.md](team-approval-notes-template.md) optionally). Exists → **link** from hub; extend owner rows; never fork a parallel team tree. Integrate without a team request → do not force `docs/team/` (may link existing CODEOWNERS/CLAUDE ownership). from-zero → team only when owners are known; never invent people.
2. **Integrate-first non-writes:** adding team docs never rewrites product-vision, requirements, architecture, ADRs, or unrelated packs.
3. Hub: Team → `docs/team/OWNERS.md` (pointer only, not an HR wiki). Monorepo: owner rows may use package paths. Approval notes: "last approved" style; no BPM. Announce `Team: create|link|skip | docs/team | owners | approval-notes`.

---

## 13. Living claims + CI structural audit (v2.5)

**When:** mode/Intent audit; user asks for living claims, truth score, docs CI, fail-on-Contradicted. Full procedure + wire: [living-claims.md](living-claims.md) · [ADR-0001](../../../docs/adr/0001-living-claims-wire-format.md).

1. **Matrix-first** — extend the claims matrix; no parallel claims wiki. Anchors `anchor.path` (+ optional symbol/hash); severity `critical|normal`; verdicts unchanged; **code wins**.
2. **Truth score** formula matches the dashboard heuristic; score is **advisory**.
3. **CI is the gate:** `critical` + `Contradicted` → non-zero from the local air-gapped `audit-claims.sh`; the gate parses the **whole matrix** (never hide existing criticals); **no network** inside the gate. Two opt-in surfaces run the same command: the `.github/workflows/docs-audit.yml` example and a Vercel `buildCommand` ([vercel-ci.md](vercel-ci.md)). Ask `ci-surface.sh detect`/`read` for one verdict (`pass|fail|pending|absent`; skip/ignore/cancel → `absent`); when both surfaces exist both must pass; a failing audit inside the Vercel build blocks the rest of that build.
4. Graceful v0: no matrix → skip/warn; missing severity → `normal`. Agent audit reads stay **diff-first** (§6.0); helpers ≠ gate. Do not invent code to match docs; no auto-commit.

Announce: `Living-claims: v0 | matrix: path|none | CI-gate: audit-claims | surface: github-actions|vercel|both|none | verdict: pass|fail|pending|absent|n/a | score: advisory | Audit-scope: diff-first`.

---

## 14. Go/no-go decision trail (v2.5.4)

**When:** user asks go/no-go, Gate A/B, production gate, "de prototipo a producción", or a signed decision; or a project already has §20 Gate A/B tables. **Home:** create/refresh `docs/ops/go-nogo.md` from [go-nogo-template.md](go-nogo-template.md); adopt an evolved equivalent path — no second trail; optional one ADR that links the signed file.

This is an **ops / TO-BE** record (dual-plane): not a claims-matrix row, not a code claim. **living-claims CI ≠ production go/no-go** — never auto-fill Gate answers from `audit-claims.sh` or a green claims job.

### 14.1 Write the trail

1. Find the project's §20 Gate A/B tables; **copy criteria verbatim** (no parallel product checklist; none in-repo → `_paste from project §20_` + **HITL**; never invent product facts).
2. Answer each row **Sí / No / N/A justificado / unanswered**. **Sí** requires a pointer to code or runnable evidence — **never invent a Sí**; no pointer → unanswered or No. **N/A justificado** needs one-line why. Unclear → HITL. Write **one residual-risk sentence** (empty → incomplete).

### 14.2 Decision rules (locked)

| Block | Rule |
|-------|------|
| **Gate A** | Any **No** → Decision **cannot be Go**. |
| **Gate B** | **No** only with **owner + due date**; missing either → incomplete; cannot sign Go. |

Agents may propose tables and record **No-Go**; **Go** requires the human captain to sign — agents never auto-sign. **No greenwash:** never rewrite a No into Sí.

### 14.3 Hub + non-writes

Hub Key Links: optional pointer to `docs/ops/go-nogo.md` when it exists. Adding the trail never rewrites narrative docs or flips claims-matrix verdicts to justify a Sí. Announce `Go-nogo: create|link|skip | path | Decision: unanswered|Go|No-Go | residual-risk: yes|no | captain: HITL|signed`.

---

## 15. Prototype → production coverage (Apéndice A)

**When:** user mentions Apéndice A, production checklist, SEV runbooks, threat model, or the honesty map. Signed Gate A/B → **§14** (do not steal); production-harden → **[§17](#17-production-harden-dod)** (no second Appendix A table). **SSOT:** [prototype-to-production.md](prototype-to-production.md) — honesty matrix only; do not copy the table here.

Load the map; follow **generates | audits | out-of-scope (captain)** per artifact; tool proposes, human is captain; never claim **generate** for audit/out rows; never invent missing artifacts (threat model, SEV runbooks, data inventory); Gate A/B *signing* is captain ([§14](#14-gono-go-decision-trail-v254) proposes the trail). Announce `P2P-coverage: loaded | generate: … | audit: … | captain: …`.

---

<a id="16-product-domain-minimo"></a>
## 16. Product domain Mínimo (v2.5.6 · Pedro norte §2)

**When:** project-level from-zero / bootstrap / adopt-full; integrate (map + gaps); audit when a product-domain doc is already in the [§6.0](#60-change-set-diff-first) set or the announced docs-universe. **Not when:** named feature/plan only; Sólido edges ([§18](#18-solido-statestransitions)); go/no-go ([§14](#14-gono-go-decision-trail-v254)); Appendix A ([§15](#15-prototype--production-coverage-apendice-a)). Does not reuse §14–§15.

### 16.1 Closed checklist (Mínimo)

| # | Item | Present means |
|---|------|---------------|
| 1 | Problem · user · JTBD | One page (or one authority) names problem, user, job-to-be-done |
| 2 | MVP scope + non-goals | In vs later/out — **both** listed |
| 3 | Critical flows | **alta · login · valor · pago · baja/export** — each scored |
| 4 | Success metrics | **1–2** metrics (not a dashboard dump) |
| 5 | Killer assumptions | Named assumptions that would kill the bet if false |

**Home (proposal):** `docs/product-vision.md` — or the **evolved equivalent** (`VISION.md`, README product section, `docs/domain.md`): that is the home; never force a filename over the captain. Other items may live on that page or one linked authority each. No parallel vision tree.

<a id="162-presence-tokens-closed"></a>

### 16.2 Presence tokens (closed)

Not §6.3 verdicts; do not insert matrix rows for product narrative unless asked. **Present** (real content) · **Partial** (topic mentioned but incomplete) · **Missing** (not found in scope) · **N/A** (critical flow only, with one-line evidence — not a synonym for Missing). **Missing stays Missing**; empty headings / leftover TBD after propose = Partial; never greenwash.

### 16.3 Propose (from-zero / bootstrap / adopt-full)

Use the §1 interview; write the checklist into the adopted/proposed home; label each fact **Confirmed / Inferred (code) / gap**; never invent JTBD, metrics, flows, or **killer assumptions** (unknown → gap + ask once). **Never invent product facts.** Critical flows: list all five; N/A only with evidence. Announce `§2 Mínimo: proposed | home: <path> | gaps: <n>`.

### 16.4 Propose (integrate / adopt-integrate)

Detect the evolved product-domain authority and **adopt it**; map the five items + gap notes; never rewrite the captain's vision or create `product-vision.md` beside an authority; reshape → HITL. Announce `§2 Mínimo: mapped | home: <evolved path> | layout: adopted | gaps: <ids>`.

<a id="165-audit-presence"></a>

### 16.5 Audit presence

Stay on the §6.0 path list (no tree walk to find vision). No product-domain doc in scope → skip, announce `§2 Mínimo: n/a (not in audit scope)`. In scope → score each item with §16.2 tokens; flows are **five** rows; **Missing stays Missing**; emit the presence table in the audit summary (optional [§6.9](#69-recommend-review-human-vs-agent) block, `Audience: human`). Announce `§2 Mínimo: presence | … | home: <path|n/a>`.

### 16.6 Non-goals

Writing a real product's JTBD in this skill repo · greenwashing Missing · forcing `product-vision.md` over an evolved home · reusing §14/§15 · new CLI / verdicts / wire changes · changing §6.0 diff-first.

---

<a id="17-production-harden-dod"></a>
## 17. Production-harden DoD (v2.5.8 · Pedro norte §2 / §20)

**When:** user says production-harden / "no volver a prototipo", typically after a domain-changing PR. A **DoD overlay** on sync + scoped audit — not a fourth write-policy; §6.0 stays locked. Checklist SSOT: [quality-checklist.md](quality-checklist.md) **Production-harden DoD**.

### 17.1 DoD (closed)

1. Intent=`production-harden`; stay on the §6.0 change set.
2. Set changes **domain** (invariants, critical flows, product-domain home, money/auth/slot rules) → **update living claims / matrix**; no skip; Missing/Contradicted stay honest — **no greenwash OK**.
3. Re-check **§2 Mínimo** presence if a product-domain doc is already in scope ([§16.5](#165-audit-presence)); score **Sólido** presence ([§18.4](#184-audit-presence)) — a critical entity with no transition map is **Missing**.
4. A §20 / go-nogo trail in scope → copy criteria; **never invent a Sí**; signing is [§14](#14-gono-go-decision-trail-v254); living-claims CI ≠ production go/no-go.
5. Tick the quality-checklist **Production-harden DoD** rows before reporting done. **Human captain** signs; HITL when unclear; no auto-merge.

Announce: `Production-harden DoD: applied|n/a | domain-changed: yes|no | claims: updated|unchanged|gap | §2: … | §20: … | captain: HITL`. **Non-goals:** inventing entity states / flag soup ([§18](#18-solido-statestransitions)), new CLI/CI, inventing a Sí, forcing filenames over evolved homes.

---

<a id="18-solido-statestransitions"></a>
## 18. Sólido states/transitions (v2.5.9 · Pedro norte §2)

**When:** project-level from-zero / bootstrap / adopt-full; integrate (map + gaps); audit when a product-domain / domain-model doc is already in scope; production-harden when those docs are already in scope. Does not renumber or replace §14–§17.

### 18.1 Closed artifact (no flag soup)

One short table **or** one link to the captain's existing authority — no parallel state wiki, **never invent domain states**, **no flag soup** (booleans/feature flags are not states).

| Column | Meaning |
|--------|---------|
| **entity** | Core entity already named in the domain doc (or confirmed by captain/code) |
| **states** | Closed vocabulary from code or captain — never invented |
| **allowed transitions** | From → to (and who fires them), only if known; unknown → gap |
| **notes** | Evidence, N/A-with-evidence, or link |

**Home (proposal):** the adopted product-domain / architecture authority — never a second domain tree; the captain's existing `docs/domain.md` etc. wins. **Critical entity:** one the in-scope domain doc (or code evidence in the set) treats as core to the product bet (money, auth, lifecycle, slot) — no invented roster by walking the tree. Presence tokens: reuse [§16.2](#162-presence-tokens-closed); **Missing stays Missing**.

### 18.2 Propose (from-zero / bootstrap / adopt-full)

List only entities already named (interview/code/§16 home); write the table or link into the adopted/proposed home (Confirmed/Inferred/gap); unknown transitions → gap + ask once — an empty table of invented rows is worse than a gap. Announce `Sólido states/transitions: proposed | home: <path> | entities: <n> | gaps: <n>`.

### 18.3 Map (integrate / adopt-integrate)

Detect the evolved home and **adopt it**; map core entities → table or link + gap notes; never rewrite the captain's domain model or force a filename; reshape → HITL. Announce `Sólido states/transitions: mapped | home: <evolved path> | layout: adopted | gaps: <ids>`.

<a id="184-audit-presence"></a>

### 18.4 Audit presence

Stay on the §6.0 path list (no tree walk). No domain doc in scope → skip, announce `Sólido states/transitions: n/a (not in audit scope)`. In scope → score each **critical entity**'s transition map with §16.2 tokens: heading without table/link = **Partial**; flags-as-states = **Partial**; never invent states; **Missing stays Missing**; under production-harden / shipping language a critical entity without a map is **Missing** ([§17](#17-production-harden-dod) tie). Emit the presence table (optional [§6.9](#69-recommend-review-human-vs-agent), `Audience: human`). Announce `Sólido states/transitions: presence | … | home: <path|n/a>`.

### 18.5 Non-goals

Inventing state machines or flag soup · forcing filenames · greenwashing · renumbering §14–§17 · cascade engine · new CLI/verdicts · tree walks to find domain docs.

---

<a id="19-cold-agent-readable"></a>
## 19. Cold-agent readable (v2.5.10)

**When:** writing or promoting plan / feature packs ([§3](#3-feature-autopilot--plan-v13--v2--skill-v15)); ideally every artifact this skill writes or audits. **Binding:** a cold agent with no prior chat must recover the **same intent** the file was created with — no dual interpretation. Complements: if you cannot point to where it is, it does not exist.

### 19.1 Recoverable from the file alone (closed)

Required on plan / feature / promote; reuse existing template sections (no second SSOT):

| Recoverable | Lives in | Fail if |
|-------------|----------|---------|
| **Intent** | Problem / Purpose / Outcome | "as we discussed"; chat-only; two plausible readings |
| **Success criteria** | Acceptance criteria | empty or only implied |
| **Non-goals** | Out of scope | omitted when scope could read two ways |
| **Next actions** | Next actions / Promotion | nothing doable without chat |

Forbidden: "as we discussed", "per the chat", any pointer existing only in conversation. Missing intent / dual reading → **gap** (or HITL); never invent product intent; **Missing stays Missing**.

### 19.2 Plan / feature / promote

Fill the template so §19.1 is recoverable without chat. Promote (§3.6 + [implementation-bridge.md](implementation-bridge.md)): the pack recovers the plan's **same intent** (or names the regime change); success/non-goals/next actions never drop into chat. Cluster indexes: Purpose + child links recover why the cluster exists.

### 19.3 Writes / audits (ideally all)

Quality-checklist **Cold-agent readable**. On audit of a written artifact in the [§6.0](#60-change-set-diff-first) set: dual interpretation or missing intent → gap/HITL, never OK. No tree walk for chat leftovers.

### 19.4 Reconcile / dual-plane

A TO-BE plan marked **living** ([§6.8](#68-reconcile-classification-plansmds)) must stay cold-agent readable; chat-only / dual-reading living plans → **orphan** or HITL — not the living SSOT. Does not change who-wins: AS-IS still code; TO-BE still one living SSOT. **Non-goals:** rewriting all consumer plans, inventing intent, second SSOT.

---

<a id="20-plans-layout"></a>
## 20. Plans layout (creator folder + archive-on-finish · v2.5.11)

**Binding:** new plans live under `docs/plans/<github-login>/<slug>/` (all companions inside the slug folder); finished plans move to `docs/plans/<github-login>/_archive/<slug>/`. Reuses the [plan-template.md](plan-template.md) Status enum. **Not when:** inventing a login; force-migrating existing consumer `docs/plans/<slug>/` trees without HITL; deleting history.

### 20.1 Creator path + multi-doc (new writes)

| Rule | Detail |
|------|--------|
| **Creator segment** | `<github-login>` = the GitHub user who **creates** the plan (§20.2); never invent |
| **Slug folder** | kebab-case; one plan ≈ one slug; `README.md` = ordered index; companions are siblings |
| **Forbidden (new writes)** | Loose files at `docs/plans/` root; folders without the creator segment |

Existing consumer trees at `docs/plans/<slug>/`: **adopt** — reads/updates stay on the evolved path until the captain asks to move; no force-migrate without HITL.

### 20.2 Detect `<github-login>` (never invent)

Try in order; stop at the first **unambiguous** login; none → **HITL** (never invent `unknown`/`user`/a guess): 1) `gh api user -q .login` when authenticated; 2) git author mapped to GitHub unambiguously (`git config github.user`; `login@users.noreply.github.com` email; or single-token `user.name` that `gh api users/<name> -q .login` returns as the same login); 3) HITL: "Which GitHub login owns this plan?". Ambiguous author → HITL; do not pick the repo owner by default. Announce `Plans creator: <login> | HITL` with the plan path.

### 20.3 Archive-on-finish

On plan / promote / sync / audit when a plan folder is in the change set (do **not** hunt outside the set): Status `Shipped` | `Cancelled` | `Superseded`, or the plan was promoted → **archive** the whole slug folder to `docs/plans/<github-login>/_archive/<slug>/`. `Planned`/`In progress` or finished-but-not-in-set → no. Legacy flat path that is finished → do not invent a login to archive under; HITL: migrate under a creator `_archive/` or leave in place (prefer leave).

| Situation | Action |
|-----------|--------|
| Default | **Move** the folder; update hub/roadmap/pack links |
| Links would break + HITL says keep a pointer | **Stub** README at the old path (Status + one link) — prefer move + update links |
| History | **Do not delete**; git keeps earlier commits |

Archives stay [§19](#19-cold-agent-readable).

### 20.4 Reads / updates

New writes → §20.1 path. Updates → write where the plan already lives (creator folder, archive, or adopted flat tree). After a finish trigger → §20.3. Multi-doc → companions never leave the slug folder.

### 20.5 Non-goals

Force-migrating consumer trees · bulk-rewriting this repo's historical plans · changing `docs/features/<slug>/` · new Status tokens/CLI · inventing a login · renumbering §14–§19 · changing §6.0.

---

<a id="21-vibe-proof-auditor-bridge"></a>
## 21. Vibe-proof-auditor bridge (HITL propose · v2.5.15)

**When:** **plan mode** on a tree with an **auditable** code/skill contract and architecture docs **weak/absent**. Full procedure: [vibe-proof-bridge.md](vibe-proof-bridge.md). Sibling skill — **do not merge products**; does not reuse/renumber §9 or §14–§20.

### 21.1 Offer gates (closed)

| Gate | Action |
|------|--------|
| **no executable contract** | **Skip** |
| **strong living architecture** | **Skip** — do not offer |
| Auditable code + architecture weak/absent | **Offer** (default) or **mandate** |

**strong living architecture** only if you can **point** to: adopted architecture authority + real existing paths/packages + not a stub/TBD leftover + no Contradicted matrix rows and architecture claims not Missing. File existence ≠ living; unclear → not strong; **Missing stays Missing**.

### 21.2 HITL propose vs mandate

Default (no mandate): one **vibe-proof HITL propose** after Stage A — "Hay código auditable y la arquitectura documentada está floja o ausente. ¿Corro vibe-proof-auditor y pliego los findings en acceptance / MVP / next actions del plan?" Wait; captain no → `skip:declined`; **no silent auto-run**. Internal call only with explicit mandate ("close gaps", "listo para prod", "asegurá huecos") or a vibe-proof flag — never on every plan; still announce.

### 21.3 Fold (not a second SSOT)

Captain yes (or mandate) → load the sibling; fold Findings/P0–P1 into the plan's **Acceptance / MVP / Next actions** ([§19](#19-cold-agent-readable): `id` + path + note; pointer to the report OK; never dump the full report). Dual-plane: findings = AS-IS; plan rows = TO-BE. Sibling absent → `skip:absent`; hint once; leave Missing. Announce `Vibe-proof: n/a | skip:<no-code|strong-arch|declined|absent> | HITL | mandate | folded`.

### 21.4 Non-goals

Merging products · copying scoring/gates · silent auto-run · second SSOT · full report dump · inventing a Sí · renumbering §9 or §14–§20.

---

<a id="22-pstack-plan-bridge"></a>
## 22. Pstack plan bridge (bake + HITL · v2.5.19)

**When:** plan mode writes or refreshes a plan. Full procedure: [pstack-bridge.md](pstack-bridge.md). Sibling — **do not merge products, do not vendor pstack**; does not reuse/renumber §9, §21, or §14–§20.

### 22.1 Bake (always-on)

Write/refresh the plan so a cold agent can recover (no plugin required):

| Rule | Plan home |
|------|-----------|
| **subtract-before-add** | Non-goals / MVP out / what to delete first |
| **attack the premise** | Open questions when scope is fuzzy or prior fixes failed |
| **falsifiable acceptance** | Prove-it predicates (not vibes) |
| **verifiable next actions** | Independently verifiable units |
| **one-way doors** | ≥2 **structurally distinct** approaches in Open questions / Approach (or HITL) |
| **experience/outcome first** | Outcome over implementation convenience |

[§19](#19-cold-agent-readable) stays binding.

### 22.2 HITL propose vs skip

**Default (pstack present, no prior yes):** one **pstack HITL propose** after Stage A — "Hay pstack (`/architect` / `/figure-it-out`) en el host. ¿Corro `/architect` (o `/figure-it-out` si el trabajo es grande y ambiguo) **with checkpoint** y pliego los findings en Acceptance / MVP / Next actions / Open questions del plan?" Wait; no → `skip:declined`; **no silent auto-run**; always **with checkpoint** — never let architect implement. Absent sibling → `skip:absent`; hint once; bake still applies. User already said "run `/architect`" / "with pstack" in this session → treat as yes (announce `HITL`; still checkpoint).

### 22.3 Fold (not a second SSOT)

Captain yes → load the sibling; fold design/framing/tradeoffs into **Acceptance / MVP / Next actions / Open questions** ([§19](#19-cold-agent-readable): `id` + path + note; never dump the full sibling output). Dual-plane: findings = AS-IS; plan rows = TO-BE. Absent after yes → `skip:absent`; leave Missing. Announce `Pstack: n/a | skip:absent|declined | HITL | folded`.

### 22.4 Non-goals

Vendoring pstack · copying skill bodies · silent auto-run · second SSOT · full sibling dump · replacing §21/§9 · renumbering §14–§21.

---

## Completion template (all modes)

```
Scope: …
Mode: …
Intent: integrate | audit | from-zero | production-harden | n/a
Variant: …              # adopt only; arkgate-bridge when bridge sub-flow
Maturity: …
Out: root | sandbox:path
ArkGate: none | detected (<signals>)
Code inventory: yes/no
Claims matrix: path or n/a | OK/Partial/Missing/Contradicted counts
Audit-scope: diff-first | docs-universe (change set unusable) | full-tree (opt-in) | n/a
Created: … / Updated: …
Non-writes: … / ADRs: … / Coverage matrix: yes/no
Promotion plan: …       # sandbox
Open questions: …
Recommend review: n/a | human | agent   # §6.9 (trigger / class / pointers)
§2 Mínimo: n/a | proposed | mapped | presence          # §16; Missing ≠ OK
Production-harden DoD: n/a | applied                    # §17; domain change → claims/matrix
Sólido states/transitions: n/a | proposed | mapped | presence   # §18; Missing ≠ OK
Cold-agent readable: n/a | applied | gap | HITL         # §19; plan/feature/promote required
Plans layout: n/a | creator:<login> | HITL | archived   # §20
Vibe-proof: n/a | skip:<no-code|strong-arch|declined|absent> | HITL | mandate | folded   # §21
Pstack: n/a | skip:absent|declined | HITL | folded      # §22; bake always
Suggested next Intent: …
```
