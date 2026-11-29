> **For Claude:** REQUIRED SKILL: Use gaspol-execute to implement this plan.
> **CRITICAL:** This plan specifies real integrations. During execution,
> NEVER substitute placeholders for real data sources without explicit
> user approval. If a data source doesn't exist yet, STOP and ask.
> **Progress ledger — HARD PER-PHASE GATE:** `.gaspol/progress/PROGRESS-<TICKET>.md` (TICKET = this plan's ticket, from the header below; created by `gaspol-plan` at plan-write time — see Plan Document Header step 7). After EACH phase and **BEFORE** starting the next, STOP and do BOTH: (a) tick that phase's `## Checklist` line, (b) append a `## Log` line ending with the handoff cursor. This is **blocking**, like a test gate: no next phase until both are written. **Never batch all updates at the end** — a crash mid-run must leave a truthful state, not a stale one. Update ONLY this file — never the shared `.gaspol/progress.md` (that keeps concurrent plans from clobbering each other). **Backward compatibility:** older ledgers at `.gaspol/progress/<slug>.md` or the shared `.gaspol/progress.md` are STILL READ when a plan's header names them — only NEW plans write the `PROGRESS-<TICKET>.md` path.
> **Self-contained:** this plan is the COMPLETE spec. It must be executable by an agent with **no other context** — a fresh post-`/compact` session, or an external executor in a separate process that cannot see this chat or read a linked PDF. Every file path, contract, config key, and convention it needs is written here **verbatim**, not merely referenced. If it lives only in the conversation, copy it in.

**Ticket:** IDS-25
**Ledger:** .gaspol/progress/PROGRESS-IDS-25.md
**Spec:** docs/plans/2026-11-29-IDS-25-senior-qa-spec.md
**Format:** waves-v1

**Verification commands:**
- detect-stack: no stack markers for this project — verification is plan-declared only

## Goal

Add a **Senior QA** at the end of every ticket: a fresh Opus agent that reads a per-project domain
contract (`docs/qa/DOMAIN.md`, built from industry best practice researched with Firecrawl +
NotebookLM and approved by the owner), drives the running app, and judges whether business rules and
UI/UX are *right for that business*. Business-rule violations and confirmed UX severity-4 findings
BLOCK merge. Every touched rule it verifies is left behind as a permanent Playwright / Maestro test
tagged with the rule id, and that domain suite runs deterministically on every later ticket. The
touched rules are also written into the spec and plan *before* code is built (shift-left). The spec
(`docs/plans/2026-11-29-IDS-25-senior-qa-spec.md`) is the binding authority; its decision tables
D1–D14 and A1–A6 are restated below where each one is built.

## Architecture Context

From `CLAUDE.md` of this repo (gaspol-dev 1.34.0, a skills repository — markdown IS the executed
surface):

- **Finish chain** `skills/gaspol-finish/SKILL.md`: Step 1 `gaspol-verify` → Step 2 `plan-verifier`
  → Step 3 Tier 1 review → Step 4 `gaspol-sync-docs` → offers. Body 17,448 bytes; target ≤ 18,000;
  hard ceiling < 20,000 (`tests/ticket-scripts/test-skill-size.sh`). `test-finish-fix-loop.sh` pins
  the four mandatory step names — the new step is **Step 2b** so none shift.
- **Brainstorm** `skills/gaspol-brainstorm/SKILL.md` body 17,640 bytes. **Plan**
  `skills/gaspol-plan/SKILL.md` body 17,928 bytes — 72 bytes to the 18,000 target, so Phase H moves
  detail into `skills/gaspol-plan/references/plan-details.md` and adds one pointer line.
- **Live App Check** `skills/_shared/live-app-check.md` + `skills/gaspol-execute/scripts/detect-app-target`:
  lanes, adb's four device states, the `not run` rule. Its mobile lane only screenshots.
- **Research** `skills/gaspol-research/SKILL.md` Phase 3: Firecrawl finds/reads, `notebooklm`
  synthesises with citations; no fallback to `WebSearch`; public URLs only.
- **Refuter** `skills/gaspol-review/SKILL.md` Step 2.5: default REFUTED, unverifiable = CONFIRMED.
- **Fix loop** `skills/_shared/fix-loop.md`. **Regression gate** `skills/gaspol-debug/scripts/regression-gate`.
- **Model rule** `skills/gaspol-verify/scripts/model-gate`: `JUDGE_PAT='reviewer|verifier|simplifier|refuter'`,
  `EXEC_PAT='implementer'`; other files declare `model-tier: judge|exec`. Opus judges, Sonnet works:
  Senior QA (judge) never writes test files; a Sonnet writer does (`model-tier: exec`).
- **House exit contract:** 0 ok / 1 BLOCKING / 3 UNKNOWN (STOP and ask) / 4 not applicable (never a
  pass). Invocation via `"${CLAUDE_PLUGIN_ROOT:?…}/skills/..."`, gated by
  `tests/ticket-scripts/test-kb-no-hardcoded-path.sh`; directly invoked scripts listed in
  `DIRECT=(...)` of `tests/ticket-scripts/test-scripts-executable.sh`. `core.fileMode = false`: use
  `git update-index --chmod=+x <file>`.
- **Owner's browser rules** (binding on every agent prompt that drives a browser): headed, ONE window
  opened once and never closed and reopened, `connectOverCDP` to reuse it, `workers: 1`,
  `retries: 0`, max 2 runs; failing run → find the cause before the second.
- **Owner's test-run rules:** max 4 workers per test command; one heavy command at a time.

## Tech Stack

Bash (BSD-compatible: `grep -E`, no `\|` in basic regex), markdown skills and agents, Playwright MCP,
mobile-mcp (soft), axe-core, `@playwright/test` and Maestro in the **target** project, `notebooklm` +
Firecrawl via `gaspol-research`.

## Data Integration Map

| Feature | Data Source | Hook/API | Exists? | Action |
|---------|-----------|----------|---------|--------|
| Domain rules | `docs/qa/DOMAIN.md` in the target project | `domain-lint`, `agents/senior-qa.md` | No | Create format (B) and lint (A) |
| Rule → test traceability | `tests/e2e/domain/*.spec.ts`, `.maestro/domain/*.yaml` titles `@RULE-<n>` | `domain-lint --coverage` | No | Create (A) |
| Industry best practice | `gaspol-research` (Firecrawl + `notebooklm`) | `skills/gaspol-research/SKILL.md` Phase 3 | Yes | Use existing; public URLs only |
| Domain playbook | vault `30-Knowledge/playbook-*`, `capabilities/` | `skills/_shared/kb-root` | Yes | Use existing, soft; label `[owner: <note>]` |
| App lane | `detect-app-target` + `live-app-check.md` | `skills/gaspol-execute/scripts/detect-app-target` | Yes | Use existing |
| Web driving | Playwright MCP | `browser_navigate`, `browser_snapshot`, `browser_take_screenshot`, `browser_run_code_unsafe` | Yes | Use existing |
| Mobile driving | mobile-mcp | its MCP tools | No | Soft reference (D9) |
| Accessibility | axe-core in the live page | Playwright MCP | No (unproven) | Prove in C first |
| Permanent tests | target project `@playwright/test` / Maestro CLI | `npx playwright test --grep @RULE-`, `maestro test` | No | Writer protocol (E); offer to add the runner when absent |
| Refuter | `gaspol-review` Step 2.5 pattern | Agent dispatch `model: "opus"` | Yes | Reuse |
| Ledger | `.gaspol/progress/PROGRESS-<TICKET>.md` | `ledger-gate` | Yes | New `senior-qa:` and `domain-specs:` lines |

## Completeness notes (apply to every phase)

- **Observability rung for prose files:** not applicable at runtime — markdown has no log. It lives in
  the ledger lines and the scripts' stdout/stderr, specified in A and F.
- **Out of scope** (spec "Not in scope"): Playwright Test Agents themselves, Stryker, monocart,
  visual regression, Lighthouse CI.

## Execution Waves

From `plan-waves` (exit 0, `plan-waves: OK — 10 phase(s), 6 wave(s)`; Phase J added mid-run, D15):

```text
wave 1 lane 1: A
wave 1 lane 2: B
wave 1 lane 3: C
wave 2 lane 1: E
wave 2 lane 2: G
wave 3 lane 1: D
wave 3 lane 2: H
wave 4 lane 1: J
wave 5 lane 1: F
wave 6 lane 1: I
phase A complexity=complex model=sonnet effort=high review=opus
phase B complexity=medium model=sonnet effort=medium review=none
phase C complexity=light model=sonnet effort=low review=none
phase E complexity=complex model=sonnet effort=high review=opus
phase D complexity=complex model=sonnet effort=high review=opus
phase J complexity=complex model=sonnet effort=high review=opus
phase F complexity=complex model=sonnet effort=high review=opus
phase G complexity=medium model=sonnet effort=medium review=none
phase H complexity=medium model=sonnet effort=medium review=none
phase I complexity=medium model=sonnet effort=medium review=none
```

Phase C drives the browser and must run in the main session (one window); it does not run as a
concurrent subagent lane.

---

### Phase A: domain-lint script

**Deps:** none
**Complexity:** complex — new parser with a four-state exit contract plus a coverage mode that Phase F consumes.
**Estimated time:** 15 minutes

**Files:**
- Create: `skills/gaspol-verify/scripts/domain-lint`
- Create: `tests/ticket-scripts/test-domain-lint.sh`
- Modify: `tests/ticket-scripts/test-scripts-executable.sh` (add to `DIRECT=(...)`)

**Contract** (write it verbatim into the script header):

```text
domain-lint <DOMAIN.md>
  exit 0  domain-lint: OK — <n> rule(s), status approved — <date>
  exit 0  domain-lint: OK — <n> rule(s), status draft        (valid; callers must not BLOCK on a draft)
  exit 1  domain-lint: BLOCKING — <problem>                  (one line per problem)
  exit 3  domain-lint: UNKNOWN — <why>                       (unreadable, directory, empty)
  exit 4  domain-lint: N/A — no DOMAIN.md at <path>          (never a pass)
domain-lint --coverage <DOMAIN.md> <tests-dir>...
  exit 0  rule-coverage: <n>/<m> — untested: RULE-3, FLOW-2  (informational, never BLOCKING)
  exit 3 / exit 4 as above for the DOMAIN.md argument
```

Rules checked:
- exactly one status line `^status: draft$` or `^status: approved — YYYY-MM-DD$` (spaced ` - ` also accepted);
- a rule is a line starting `- **RULE-<n>**` or `- **FLOW-<n>**`; IDs unique;
- exactly one source label per rule: `[industry: <url>]`, `[project: <path>]`, `[owner]`, `[owner: <note>]`;
- `[industry: …]` holds an `http://` or `https://` URL;
- lines inside fenced code blocks are skipped (opener 3+ backticks or tildes after ≤ 3 spaces; closer
  same character, at least as long, only blanks or CR after — the `task-brief` rule);
- zero rules → BLOCKING;
- `--coverage`: a rule counts as tested when `@<ID>` followed by a non-digit or end of line appears
  in any file under the given dirs (so `@RULE-1` does not match `@RULE-12`); only approved files count
  toward coverage, a draft prints `rule-coverage: n/a — status draft`.

**Steps:**
1. Write failing test for domain-lint on a valid approved DOMAIN.md fixture. Expected error: `FAIL: domain-lint not found or not executable`
2. Run `bash tests/ticket-scripts/test-domain-lint.sh`, confirm it fails for that reason
3. Add cases, each fixture written into a `mktemp -d` dir: valid approved; valid draft; missing status; two status lines; duplicate RULE id; rule with no label; rule with two labels; `[industry:` with no URL; `[industry: ftp://x]`; rule line inside a fence ignored; zero rules; empty file (3); directory (3); absent path (4); CRLF same as LF; `[owner: playbook-finance]` accepted; `--coverage` with `@RULE-1` and `@RULE-12` in test files against rules RULE-1, RULE-2, RULE-12 prints `rule-coverage: 2/3 — untested: RULE-2`; `--coverage` on a draft prints `n/a`
4. Run the test, confirm every case fails because the script does not exist
5. Implement `skills/gaspol-verify/scripts/domain-lint` (bash, `set -euo pipefail`; capture command output into a variable before `grep -q` — the `regression-gate` SIGPIPE lesson) with `--self-test` running three inline fixtures
6. `chmod +x` and `git update-index --chmod=+x skills/gaspol-verify/scripts/domain-lint`
7. Add it to `DIRECT=(...)` in `tests/ticket-scripts/test-scripts-executable.sh`
8. Run `bash tests/ticket-scripts/test-domain-lint.sh` then `bash tests/ticket-scripts/test-scripts-executable.sh`, confirm both exit 0
9. Commit: "feat(gaspol-dev): domain-lint — DOMAIN.md contract and rule coverage (IDS-25)"

**Verification:**
- [ ] the valid approved fixture prints `domain-lint: OK — 3 rule(s), status approved — 2026-11-29`, exit 0
- [ ] a rule with two labels exits 1 and names the rule id
- [ ] `[industry: ftp://x]` exits 1
- [ ] empty file exits 3, absent path exits 4, never 0
- [ ] `--coverage` does not count `@RULE-12` as covering `RULE-1`
- [ ] `git ls-files -s skills/gaspol-verify/scripts/domain-lint` shows `100755`

---

### Phase B: DOMAIN.md format and procedures

**Deps:** none
**Complexity:** medium — one shared reference file following the `_shared/*.md` pattern already in the repo.
**Estimated time:** 15 minutes

**Files:**
- Create: `skills/_shared/domain-file.md`
- Create: `tests/ticket-scripts/test-domain-file.sh`

**`skills/_shared/domain-file.md` must carry** (spec Part A, D7, D8, D10, D12, A1, A6):
1. Location `docs/qa/DOMAIN.md` in the target project, committed; one file per project.
2. Five sections: Business flows (`FLOW-<n>`), Roles and permissions (role × action table), States and
   transitions (allowed AND forbidden), Calculation and limit rules, Domain UX standards.
3. Rule line `- **RULE-<n>** <text> [<label>]`, the four labels and the status line, exactly as
   `domain-lint` parses them.
4. **Created once**, when the project is first built (brainstorm Phase 0, file absent). **Updated**
   only when a feature changes the business flow.
5. Draft procedure: (1) `gaspol-research` with the project domain as topic — Firecrawl finds and
   reads, `notebooklm ask` synthesises with citations; a missing tool → `research-tools: UNKNOWN` →
   STOP and ask, never another search tool; (2) merge with spec, project CLAUDE.md, code (routes,
   guards, validators, status enums), vault playbook when it resolves; (3) industry vs project
   conflict → `AskUserQuestion`, project decision wins, written `[owner]` with the reason; (4) owner
   approves via `AskUserQuestion` → `status: approved — <date>`; (5) run `domain-lint`.
6. **Security rail:** only public URLs reach NotebookLM. Spec, code, DOMAIN.md and client data are
   never uploaded.
7. Update procedure (D10): Senior QA proposes `RULE-NEW-<n>`; owner approves each; an approved rule
   blocks from the next ticket on, never retroactively.
8. A1: an approved rule contradicting a later spec is a `CONFLICT`, ruled by the owner; the fix loop
   may not overrule an approved rule.
9. A `status: draft` file never produces a BLOCKING finding.
10. D12 — the `## Domain rules touched` spec section: format (one row per rule id: id, rule text,
    2–4 example cases as `given / when / then`), written by brainstorm Phase 6, copied by
    `gaspol-plan` into the implementing phase's Verification block as `- [ ] RULE-<n>: <then>`.

**Steps:**
1. Write failing test for the domain-file reference carrying every mandatory clause. Expected error: `FAIL: skills/_shared/domain-file.md missing`
2. Run `bash tests/ticket-scripts/test-domain-file.sh`, confirm it fails for that reason
3. Add assertions (whitespace-normalised; the `near()` proximity helper pattern from `tests/ticket-scripts/test-model-rule.sh`, with its own positive control): `docs/qa/DOMAIN.md`; the five section names; the four labels; `gaspol-research`; `notebooklm`; `public URL` near `never uploaded`; `research-tools: UNKNOWN` near `STOP`; `RULE-NEW`; `CONFLICT`; `status: draft` near `BLOCKING`; `created once`; `## Domain rules touched` near `given`
4. Run the test, confirm each assertion fails
5. Write `skills/_shared/domain-file.md` (items 1–10) plus one worked DOMAIN.md example in a fenced block
6. Run `bash tests/ticket-scripts/test-domain-file.sh`, confirm exit 0
7. Extract the worked example to a temp file, run `skills/gaspol-verify/scripts/domain-lint` on it, confirm exit 0
8. Commit: "feat(gaspol-dev): DOMAIN.md contract — format, research-backed draft, update and shift-left (IDS-25)"

**Verification:**
- [ ] `test-domain-file.sh` exits 0 and its positive control proves `near()` can fail
- [ ] the worked example, outside its fence, passes `domain-lint` with exit 0
- [ ] the file states only public URLs reach NotebookLM and spec, code and client data are never uploaded

---

### Phase C: prove axe-core injection through Playwright MCP

**Deps:** none
**Complexity:** light — a probe whose only output is recorded evidence of which injection method works.
**Estimated time:** 10 minutes

**Files:**
- Test: evidence recorded in `.gaspol/progress/PROGRESS-IDS-25.md` `## Keputusan saat jalan` (no repo file)

**Steps:**
1. Write failing test for axe availability on a probe page. Expected error: `ReferenceError: axe is not defined` from `browser_evaluate("typeof axe === 'undefined' ? (()=>{throw new ReferenceError('axe is not defined')})() : 'ok'")`
2. Serve a probe page from the scratchpad (`python3 -m http.server`) holding an `<img>` with no `alt` and a `<button>` with no name; open it in the one headed window; evaluate the expression; confirm the ReferenceError
3. Method 1: `browser_run_code_unsafe` with `await page.addScriptTag({ url: 'https://cdn.jsdelivr.net/npm/axe-core@4/axe.min.js' })`, then `await page.evaluate(() => axe.run())`
4. Refused by CSP or offline → method 2: download the file once into the scratchpad and `page.addScriptTag({ content })`
5. Confirm `axe.run()` reports `image-alt` and `button-name`
6. Record in `## Keputusan saat jalan`: the working method, its exact code, the two violation ids, and the failure mode of the other method (or `not tried — method 1 worked`)
7. Commit: none (evidence lives in the ledger; Phase D writes the method into the protocol)

**Verification:**
- [ ] `axe.run()` reported `image-alt` and `button-name` on the probe page
- [ ] the ledger names the working method and its CSP fallback
- [ ] only one browser window was opened

---

### Phase E: domain test writer protocol

**Deps:** B
**Complexity:** complex — defines the verified-case shape Phase D emits and the permanent-test conventions every target project inherits.
**Estimated time:** 15 minutes

**Files:**
- Create: `skills/_shared/domain-specs.md`
- Create: `skills/_shared/domain-spec-writer-prompt.md`
- Create: `tests/ticket-scripts/test-domain-specs.sh`

**`skills/_shared/domain-specs.md` must carry** (spec Part D, D11):
1. The **verified-case shape** (the interface Phase D emits):
   `rule: RULE-<n> | lane: web|android|ios | start: <url or screen> | role: <role> | steps: <ordered list, each with the locator actually used> | expect: <the rule's expected value, observed> | evidence: <screenshot path>`.
2. Locations `tests/e2e/domain/<rule-id-lowercase>.spec.ts`, `.maestro/domain/<rule-id-lowercase>.yaml`;
   test title carries `@RULE-<n>`.
3. Each test asserts the rule's expected value; a visibility-only assertion is refused.
4. Runner rules: `workers: 1`, `retries: 0`, headed, the one window reused via `connectOverCDP`,
   max 2 runs; Maestro runs one flow at a time.
5. Runner absent (`@playwright/test` not in the project's `package.json`, or `maestro` not on PATH)
   → offer via `AskUserQuestion` to add it; declined → `domain-specs: not written — <reason>`.
6. A later change to a spec's expected value is a business bug until the owner approves it; never
   "healed" silently.
7. Ledger lines: `domain-specs: written — <n> file(s) @ <sha>`, `domain-specs: not written — <reason>`.
8. The deterministic pre-run: `npx playwright test --grep @RULE- --workers=1` and
   `maestro test .maestro/domain/`; a red result is `senior-qa: BLOCKING @ <sha> — regression <ids>`.

**`skills/_shared/domain-spec-writer-prompt.md`:** first line `model-tier: exec`. Dispatch one
`general-purpose` subagent with `model: "sonnet"`. Input: the verified cases (verbatim) and the paths
from item 2. Rules: write only those files; run each new file; every file must pass before reporting;
report `DONE` with file paths and run output, or `BLOCKED` with the verbatim failure. It never edits
application code. The owner's browser and test-run rules are copied into the prompt verbatim.

**Steps:**
1. Write failing test for the domain test writer protocol pins. Expected error: `FAIL: skills/_shared/domain-specs.md missing`
2. Run `bash tests/ticket-scripts/test-domain-specs.sh`, confirm it fails for that reason
3. Add assertions: the verified-case shape fields (`rule:`, `lane:`, `steps:`, `expect:`, `evidence:`); both locations; `@RULE-`; `visibility` near `refused`; `workers: 1`; `connectOverCDP`; `not written —`; `healed` near `owner`; `--grep @RULE-`; writer prompt starts with `model-tier: exec` and names `model: "sonnet"` and `never edits application code`; positive control for the helper
4. Run the test, confirm each assertion fails
5. Write both files
6. Run `bash tests/ticket-scripts/test-domain-specs.sh`, then `skills/gaspol-verify/scripts/model-gate .`; confirm both exit 0
7. Commit: "feat(gaspol-dev): domain test writer — permanent rule-tagged Playwright and Maestro tests (IDS-25)"

**Verification:**
- [ ] `model-gate .` exits 0 with the writer prompt classified exec
- [ ] the protocol refuses a visibility-only assertion in writing
- [ ] the runner-absent path offers and records `domain-specs: not written — <reason>`, never writes a runner unasked

---

### Phase D: Senior QA protocol and agent

**Deps:** A, B, C, E
**Complexity:** complex — the interface `gaspol-finish` consumes; defines BLOCKING semantics, the refuter and the oracles.
**Estimated time:** 15 minutes

**Files:**
- Create: `skills/_shared/senior-qa.md`
- Create: `agents/senior-qa.md`
- Create: `tests/ticket-scripts/test-senior-qa.sh`

**`agents/senior-qa.md` frontmatter:**

```yaml
---
name: senior-qa
description: "Domain-aware Senior QA. Reads the project's approved docs/qa/DOMAIN.md, drives the running app, and judges business rules and UI/UX against it and against consistency oracles. Returns findings with rule id, repro steps, expected vs actual and a screenshot, plus verified cases for the domain test writer. BLOCKING on a business-rule violation or a confirmed UX severity-4 catastrophe."
model: opus
effort: high
---
<!-- model-tier: judge — read by skills/gaspol-verify/scripts/model-gate -->
```

**`skills/_shared/senior-qa.md` must carry** (spec Parts B and C, D3, D4, D9, D13, D14, A1, A3, A4):
1. Inputs the orchestrator passes (A3): DOMAIN.md path and its `domain-lint` line, spec path,
   `BASE..HEAD`, the `detect-app-target` lane line, the app URL it started, the domain pre-run result,
   and that the headed window is already open and must not be closed.
2. Eight steps: select touched flows/rules; derive cases (happy, boundary, forbidden role, skipped
   state, empty/malformed input); drive the app (Playwright MCP web, mobile-mcp mobile); UX pass
   (axe-core by the method Phase C recorded, Nielsen's 10 heuristics, DOMAIN.md UX standards,
   severity 0–4, and the axe limit stated: passing axe does not mean accessible); evidence per
   finding; propose `RULE-NEW-<n>`; consistency oracles — history, product, comparable products,
   standards, purpose (Bolton's FEW HICCUPPS) → `ORACLE-<kind>`; return verified cases in the shape
   of `skills/_shared/domain-specs.md` item 1.
3. Finding format `<id> | <class> | steps | expected | actual | <screenshot>`; no id or no screenshot
   → dropped.
4. Classes: `BUSINESS` (approved rule violated → BLOCKING), `UX-4` (→ refuter → BLOCKING when
   confirmed), `UX-0..3` (→ `## Utang terbuka`), `CONFLICT` (never BLOCKING, owner rules),
   `ORACLE-<kind>` (advisory, never BLOCKING), `PROPOSED` (`RULE-NEW-<n>`).
5. Draft DOMAIN.md → every finding advisory.
6. Refutation: each BUSINESS and UX-4 finding goes to one refuter (`model: "opus"`,
   `model-tier: judge`, the `gaspol-review` Step 2.5 pattern); refuted → dropped; unverifiable → kept.
7. Mobile (D9): mobile-mcp absent → print `claude mcp add mobile-mcp -- npx -y @mobilenext/mobile-mcp@latest`
   (verbatim from https://github.com/mobile-next/mobile-mcp, checked 2026-11-29; plugin alternative
   `/plugin marketplace add mobile-next/mobile-mcp` then `/plugin install mobile-mcp@mobile-mcp`) and
   record mobile flows `not run — mobile-mcp not installed`; adb states come from `live-app-check.md`.
8. Ledger states table verbatim from spec Part C (`PASS @ <sha>`, `BLOCKING @ <sha> — <ids>`,
   `not run — <reason>`, `N/A — <reason>`), A4's re-run scope, the IDS-21 reuse rule.
9. Browser rules verbatim (see Architecture Context).
10. What it does NOT do: write test files (the exec writer does), check rules absent from DOMAIN.md
    except as advisory oracles, guarantee coverage.

**Steps:**
1. Write failing test for the Senior QA agent and protocol pins. Expected error: `FAIL: agents/senior-qa.md missing`
2. Run `bash tests/ticket-scripts/test-senior-qa.sh`, confirm it fails for that reason
3. Add assertions: frontmatter parses (fence closed, `name`, `description`, `model: opus`, `effort: high`); `model-tier: judge`; all six classes; `CONFLICT` near `never BLOCKING`; `ORACLE-` near `advisory`; `UX-4` near `refuter`; `draft` near `advisory`; `screenshot` near `dropped`; `FEW HICCUPPS`; `does not mean accessible`; `mobile-mcp not installed`; the four ledger prefixes; `never closed`; `domain-specs.md` pointer; positive control
4. Run the test, confirm each assertion fails
5. Write `skills/_shared/senior-qa.md` (items 1–10) and `agents/senior-qa.md` (frontmatter above; body: role, read the protocol first, output contract)
6. Run `bash tests/ticket-scripts/test-senior-qa.sh`, then `skills/gaspol-verify/scripts/model-gate .`, then `bash tests/ticket-scripts/test-skill-frontmatter.sh`; confirm all exit 0
7. Commit: "feat(gaspol-dev): senior-qa agent and protocol — domain-aware business and UX review (IDS-25)"

**Verification:**
- [ ] `model-gate .` exits 0 with `agents/senior-qa.md` classified judge
- [ ] the protocol names the exact axe method Phase C recorded
- [ ] `CONFLICT`, `ORACLE-<kind>` and every finding on a draft DOMAIN.md are written as never BLOCKING
- [ ] the agent body says it never writes test files

---

### Phase J: gaspol-qa skill — the Step 2b orchestration, callable on its own

**Deps:** A, D, E
**Complexity:** complex — new skill that owns the merge-gate flow `gaspol-finish` will delegate to, plus four registration surfaces.
**Estimated time:** 15 minutes

Added mid-run by owner decision D15 (spec). The orchestration that Phase F originally wrote into
`gaspol-finish` lives here instead, so it exists once.

**Files:**
- Create: `skills/gaspol-qa/SKILL.md`
- Create: `tests/ticket-scripts/test-gaspol-qa.sh`
- Create: `tests/skill-triggering/prompts/gaspol-qa.txt` (naive intent prompt, e.g. "cek dong apakah alur kasir dan tampilannya sudah benar sebelum saya rilis")
- Modify: `tests/skill-triggering/run-all.sh` (list it)
- Modify: `hooks/session-start.sh` (one routing line: `QA business flow / UX review ........... gaspol-qa`)
- Modify: `skills/using-gaspol/SKILL.md` (one routing-table row)
- Modify: `tests/ticket-scripts/test-kb-no-hardcoded-path.sh` (gate the anchored `domain-lint` call, per-script positive control scanning `skills/` only — the v1.28 lesson: a control a `docs/` sentence can satisfy proves nothing)

**`skills/gaspol-qa/SKILL.md`:** frontmatter `name: gaspol-qa`, `description: "Use when you want the Senior QA to check business flow, domain rules and UI/UX of the running app — standalone, or invoked by gaspol-finish Step 2b."`. A `model-tier: judge` line is NOT needed in the skill (it dispatches; the agent declares its own tier). Body ≤ 18,000 bytes. Process, in this order — condition and consequence for each:
1. `"${CLAUDE_PLUGIN_ROOT:?CLAUDE_PLUGIN_ROOT is unset}/skills/gaspol-verify/scripts/domain-lint" docs/qa/DOMAIN.md` and `detect-app-target`.
2. No user-visible or business behaviour changed in `BASE..HEAD` → `senior-qa: N/A — <reason>`.
3. exit 4 → offer the one-time creation (`skills/_shared/domain-file.md`); declined → `senior-qa: not run — DOMAIN.md absent, creation declined: <reason>`. exit 1 → BLOCKING, fix DOMAIN.md. exit 3 → STOP and ask.
4. Start the app, open the one headed window, run the domain pre-run (`skills/_shared/domain-specs.md`); red → `senior-qa: BLOCKING @ <sha> — regression <ids>`.
5. Dispatch `gaspol-dev:senior-qa` with `model: "opus"` (`model-tier: judge`) per `skills/_shared/senior-qa.md`.
6. Refute each BUSINESS and UX-4 finding; surviving → `senior-qa: BLOCKING @ <sha> — <ids>`.
7. PASS → dispatch the writer (`skills/_shared/domain-spec-writer-prompt.md`), commit only its files, record `domain-specs:`; record `rule-coverage:` from `domain-lint --coverage`.
8. Owner modals in one `AskUserQuestion` each: `RULE-NEW` approvals, `CONFLICT` rulings. UX 0–3 appended to `## Utang terbuka`.
9. Standalone run: same ledger lines; no ledger (no ticket) → print the result and record nothing; never merges, never pushes.
10. Re-run after a fix: the failed rules plus the rules touched by `<sha>..HEAD` (A4).

**Steps:**
1. Write failing test for the gaspol-qa skill carrying the Step 2b flow. Expected error: `FAIL: skills/gaspol-qa/SKILL.md missing`
2. Run `bash tests/ticket-scripts/test-gaspol-qa.sh`, confirm it fails for that reason
3. Add assertions: frontmatter parses with `name: gaspol-qa` and a description starting `Use when`; anchored `domain-lint`; the ten steps in order (domain-lint before pre-run before dispatch before writer); `senior-qa: N/A —`; `creation declined:`; `regression`; `BLOCKING @`; `model: "opus"`; `domain-spec-writer-prompt.md`; `rule-coverage:`; `never merges`; `session-start.sh` and `using-gaspol/SKILL.md` each name `gaspol-qa`; `tests/skill-triggering/prompts/gaspol-qa.txt` exists and is listed in `run-all.sh`; positive control
4. Run the test, confirm each assertion fails
5. Write the skill and the four registrations; widen `test-kb-no-hardcoded-path.sh`
6. Run one at a time: `test-gaspol-qa.sh`, `test-skill-frontmatter.sh`, `test-skill-size.sh`, `test-skill-references.sh`, `test-kb-no-hardcoded-path.sh`, `test-working-discipline.sh`, `skills/gaspol-verify/scripts/model-gate .`; confirm all exit 0
7. Commit: "feat(gaspol-dev): gaspol-qa — Senior QA callable on its own (IDS-25)"

**Verification:**
- [ ] `test-skill-frontmatter.sh` passes with the new skill counted
- [ ] a relative `skills/gaspol-verify/scripts/domain-lint` call planted in a temp copy is caught by `test-kb-no-hardcoded-path.sh`
- [ ] the domain pre-run sits before the Senior QA dispatch in the skill body
- [ ] a standalone run with no ledger records nothing and never merges

---

### Phase F: gaspol-finish Step 2b

**Deps:** J
**Complexity:** complex — changes the merge gate; condition and consequence must both stay in the body.
**Estimated time:** 10 minutes

**Files:**
- Modify: `skills/gaspol-finish/SKILL.md` (new `### Step 2b` between Step 2 and Step 3)
- Create: `tests/ticket-scripts/test-finish-senior-qa.sh`

**Step 2b in the body:** invoke `gaspol-qa` (D15). Read its `senior-qa:` ledger line: `PASS @ <sha>` (reused only when the sha equals `git rev-parse HEAD` and the tree is clean — IDS-21), `N/A — <reason>` and `not run — <reason>` → continue to Step 3; `BLOCKING @ <sha> — <ids>` → back to fixing via `skills/_shared/fix-loop.md`, do not proceed to Step 3.

**Steps:**
1. Write failing test for gaspol-finish carrying Step 2b with its gate. Expected error: `FAIL: gaspol-finish has no Step 2b`
2. Run `bash tests/ticket-scripts/test-finish-senior-qa.sh`, confirm it fails for that reason
3. Add assertions: `### Step 2b` after `### Step 2:` and before `### Step 3:`; `gaspol-qa`; `BLOCKING @`; `do not proceed to Step 3` (case-insensitive); `fix-loop.md`; `PASS @` near `rev-parse HEAD`; the four mandatory step names still present
4. Run the test, confirm it fails
5. Write Step 2b; keep the body ≤ 18,000 bytes (`wc -c`)
6. Run one at a time: `test-finish-senior-qa.sh`, `test-finish-fix-loop.sh`, `test-finish-gates.sh`, `test-skill-size.sh`, `test-skill-references.sh`, `test-skill-trim-finish.sh`; confirm all exit 0
7. Commit: "feat(gaspol-dev): gaspol-finish Step 2b delegates to gaspol-qa (IDS-25)"

**Verification:**
- [ ] `wc -c skills/gaspol-finish/SKILL.md` ≤ 18000
- [ ] `test-finish-fix-loop.sh` exits 0 (four mandatory steps unshifted)
- [ ] Step 2b names both the BLOCKING condition and "do not proceed to Step 3"

---

### Phase G: gaspol-brainstorm — DOMAIN.md offer and touched rules

**Deps:** B
**Complexity:** medium — two short insertions in one file at its byte budget, pattern already present.
**Estimated time:** 10 minutes

**Files:**
- Modify: `skills/gaspol-brainstorm/SKILL.md` (Phase 0 item; Phase 6 bullet)
- Modify: `skills/gaspol-brainstorm/references/phase-detail.md` (detail moved out if bytes are short)
- Create: `tests/ticket-scripts/test-brainstorm-domain.sh`

Phase 0 (architectural path): no `docs/qa/DOMAIN.md` → offer via `AskUserQuestion` to create it once
(`skills/_shared/domain-file.md`); exists and the request changes the business flow → offer to update.
Phase 6: when an approved DOMAIN.md exists, the spec gets a `## Domain rules touched` section in the
format of `skills/_shared/domain-file.md` item 10. Body stays ≤ 18,000 bytes.

**Steps:**
1. Write failing test for brainstorm offering DOMAIN.md and writing touched rules. Expected error: `FAIL: gaspol-brainstorm Phase 0 does not mention docs/qa/DOMAIN.md`
2. Run `bash tests/ticket-scripts/test-brainstorm-domain.sh`, confirm it fails for that reason
3. Add assertions: `docs/qa/DOMAIN.md` between `## Phase 0:` and `## Phase 0.5:`; `business flow` near `update`; `## Domain rules touched` inside `## Phase 6`; `domain-file.md` pointer
4. Write both insertions
5. Run one at a time: `test-brainstorm-domain.sh`, `test-skill-size.sh`, `test-skill-trim-brainstorm.sh`, `test-skill-references.sh`, `test-builder-check.sh`; confirm all exit 0
6. Commit: "feat(gaspol-dev): brainstorm offers DOMAIN.md and writes the touched rules (IDS-25)"

**Verification:**
- [ ] `wc -c skills/gaspol-brainstorm/SKILL.md` ≤ 18000
- [ ] the Phase 0 line offers via AskUserQuestion, never writes DOMAIN.md unasked
- [ ] the touched-rules section is written only when an approved DOMAIN.md exists

---

### Phase H: gaspol-plan — copy touched rules into Verification

**Deps:** G
**Complexity:** medium — one pointer line in a body with 72 bytes of headroom, detail in an existing reference file.
**Estimated time:** 10 minutes

**Files:**
- Modify: `skills/gaspol-plan/SKILL.md` (one line in "Verification Criteria per Phase")
- Modify: `skills/gaspol-plan/references/plan-details.md` (the rule)
- Create: `tests/ticket-scripts/test-plan-domain-rules.sh`

Rule: when the spec carries `## Domain rules touched`, each rule id goes into the Verification block of
the phase that implements it as `- [ ] RULE-<n>: <then>`; a touched rule assigned to no phase is a
`DROPPED` requirement (the plan-verifier verdict) and the plan is incomplete.

**Steps:**
1. Write failing test for gaspol-plan copying touched rules into Verification. Expected error: `FAIL: gaspol-plan does not mention Domain rules touched`
2. Run `bash tests/ticket-scripts/test-plan-domain-rules.sh`, confirm it fails for that reason
3. Add assertions: `Domain rules touched` in the body near `plan-details.md`; in `plan-details.md`, `RULE-<n>: <then>` and `DROPPED`
4. Write the pointer line and the rule; cut equal bytes from non-gate prose in the body if needed
5. Run one at a time: `test-plan-domain-rules.sh`, `test-skill-size.sh`, `test-skill-trim-plan.sh`, `test-skill-references.sh`; confirm all exit 0
6. Commit: "feat(gaspol-dev): gaspol-plan carries touched domain rules into phase Verification (IDS-25)"

**Verification:**
- [ ] `wc -c skills/gaspol-plan/SKILL.md` ≤ 18000
- [ ] `test-skill-trim-plan.sh` exits 0 (no gate condition or consequence moved out)
- [ ] a touched rule with no phase is named as DROPPED in `plan-details.md`

---

### Phase I: release 1.35.0

**Deps:** A, B, C, D, E, F, G, H, J
**Complexity:** medium — several files, release pattern already in the repo (`test-release-1-34-0.sh`).
**Estimated time:** 15 minutes

**Files:**
- Modify: `.claude-plugin/plugin.json` (`"version": "1.35.0"`)
- Modify: `CLAUDE.md` (Architecture rows for the new files; section "Senior QA (NEW in v1.35, IDS-25)"; agent count 4 → 5; Version line)
- Modify: `README.md` (version line, changelog entry, test count)
- Modify: `../gaspol-one/.claude-plugin/marketplace.json` and the gaspol-one README version table — a separate repository
- Create: `tests/ticket-scripts/test-release-1-35-0.sh`

**Steps:**
1. Write failing test for the 1.35.0 release surfaces agreeing. Expected error: `FAIL: plugin.json version is 1.34.0, expected 1.35.0`
2. Run `bash tests/ticket-scripts/test-release-1-35-0.sh`, confirm it fails for that reason
3. Add assertions: plugin.json, CLAUDE.md Version line and README say 1.35.0; CLAUDE.md names `skills/gaspol-qa/SKILL.md` (Architecture and Skill Routing tables, skill count 16 → 17), `agents/senior-qa.md`, `skills/_shared/senior-qa.md`, `skills/_shared/domain-file.md`, `skills/_shared/domain-specs.md`, `skills/gaspol-verify/scripts/domain-lint`; no project or client name leaks (the grep in `test-release-1-34-0.sh`)
4. Update the files; the CLAUDE.md section in the house shape: defect with evidence, what changed, the NotebookLM strategy review and its four adopted critiques, accepted costs, NOT closed (model judgement only; a generated test can still assert the wrong thing, no mutation testing; first real run on a consumer project pending; mobile needs mobile-mcp)
5. Run `bash tests/ticket-scripts/test-release-1-35-0.sh`, confirm exit 0
6. Run the full suite ONCE: `for f in tests/ticket-scripts/*.sh; do bash "$f" || exit 1; done`, confirm exit 0
7. Commit in this repo: "chore(gaspol-dev): release 1.35.0 — Senior QA (IDS-25)". gaspol-one is committed only when the owner says so at finish

**Verification:**
- [ ] the full `tests/ticket-scripts/*.sh` loop exits 0
- [ ] `grep -c '"version": "1.35.0"' .claude-plugin/plugin.json` prints 1
- [ ] CLAUDE.md's new section lists what Senior QA does NOT close
