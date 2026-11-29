**Ticket:** IDS-25

# Senior QA at the end of a ticket — domain-aware business and UI/UX review

## Design

### Problem

Every gate gaspol runs today answers *is it built as planned* (plan-verifier, spec-fidelity) or
*does it run* (Live App Check, detect-stack ladder). None answers *is it right for this business*.
Code that miscalculates a discount, lets a cashier approve their own refund, or jumps an order from
`draft` to `approved` passes all of them when the plan said the same wrong thing or said nothing.
Nothing reviews the UI/UX against what is correct for the domain either; `design_audit.py` checks
tokens and `geometry-diff` checks the mockup, not usability.

The owner wants a Senior QA at the end of the work who knows the project's business flow and domain
well enough to tell right from wrong, and who reviews UI/UX properly. Reference: the owner's
research note "Stack QA Brutal E2E Open-Source di Atas Playwright MCP" (November 2026), pasted into
the IDS-25 brainstorm. Its conclusion adopted here: no open-source agent knows a project's domain;
the tooling (Playwright MCP, mobile-mcp, axe-core) exists, the judge does not.

### Decisions taken in brainstorm (owner answers)

| # | Question | Decision |
|---|---|---|
| D1 | When does it run | Once per ticket, in `gaspol-finish`. Not per phase (token cost: one reviewer pass is ~110–190k tokens) |
| D2 | Where domain truth comes from | A per-project file, `docs/qa/DOMAIN.md`, committed in the project repo |
| D3 | What it does | Drives the running app and reports findings. **Revised by D11:** every touched rule it verifies is also left behind as a permanent test |
| D4 | Consequence of findings | Business-rule violation BLOCKS merge. UX findings severity 3–4 go to `## Utang terbuka`, never block |
| D5 | DOMAIN.md missing | Senior QA drafts it, owner approves. Unapproved rules never block |
| D6 | Approach | A — new agent + shared protocol + one finish step (B: fold into verify Layer 4, C: external tools per project — both rejected) |
| D7 | Source of the domain rules (owner, mid-brainstorm) | **Industry best practice, researched with NotebookLM**, not only the project's own code and spec |
| D8 | When DOMAIN.md is drafted | Created **once**, when the project is first built (`gaspol-brainstorm` Phase 0, file absent). Updated only when a feature changes the business flow. At finish, an absent file means an older project: Step 2b **offers** the one-time creation; declining records `senior-qa: not run — DOMAIN.md absent, creation declined: <reason>` (reason mandatory) |
| D9 | Mobile driving (builder check) | **mobile-mcp, soft-referenced** — the existing adb lane only screenshots. Absent → print its install command, record mobile flows `not run — mobile-mcp not installed`, continue |
| D10 | Keeping DOMAIN.md current (builder check) | Each run, Senior QA lists new behaviour in the diff that no rule covers and **proposes** rules (`RULE-NEW-n`). Owner approves each via `AskUserQuestion`; an approved rule blocks from the **next** ticket on, never retroactively on this one |

| D11 | Permanent tests (NotebookLM strategy review, critique #1) | Each touched business rule Senior QA verified becomes a permanent test in the target project — Playwright `.spec.ts` for web, Maestro YAML for mobile — tagged with its rule id. The existing domain suite runs deterministically at the start of every later Step 2b. Writing the files is execution (Sonnet), so a separate writer does it from QA's verified cases |
| D12 | Shift-left (critique #2) | `gaspol-brainstorm` Phase 6 writes a `## Domain rules touched` section into the spec (rule ids plus example cases); `gaspol-plan` copies each into the Verification block of the phase that implements it |
| D13 | Oracles beyond written rules (critique #4, Bolton's FEW HICCUPPS) | Senior QA also judges consistency with history, the rest of the product, comparable products, standards and the user's purpose. Such findings carry `ORACLE-<kind>`, not a rule id, and are advisory, never BLOCKING |
| D14 | UX severity 4 (critique #5, NN/g: catastrophes must be fixed before release) | A severity-4 UX finding goes to the refuter; confirmed → BLOCKING like a business finding. Severity 0–3 stays debt |

| D15 | Calling QA on its own (owner, mid-run) | A skill `gaspol-qa` (`/gaspol-dev:gaspol-qa`) holds the whole Step 2b orchestration — `domain-lint`, lane and app start, the domain pre-run, Senior QA dispatch, refutation, the writer, the ledger lines. `gaspol-finish` Step 2b only invokes `gaspol-qa` and acts on its `senior-qa:` line, so the flow is written once. Run standalone, it records the same ledger lines and never merges, and commits only the generated domain tests and a `DOMAIN.md` rule the owner approved through the D10 update procedure |

The strategy review that produced D11–D14: NotebookLM notebook
"gaspol-research: Senior QA agent strategy review (IDS-25)", 2026-11-29, ten public sources —
playwright.dev/docs/test-agents, playwright.dev/docs/accessibility-testing,
nngroup.com/articles/how-to-conduct-a-heuristic-evaluation,
nngroup.com/articles/how-to-rate-the-severity-of-usability-problems,
developsense.com/blog/2012/07/few-hiccupps, gojko.net/2020/03/17/sbe-10-years.html,
less.works/less/technical-excellence/specification-by-example,
cucumber.io/blog/bdd/example-mapping-introduction, en.wikipedia.org/wiki/Test_oracle,
synthesized.io/post/agentic-qa-myths-debunked. Critique #3 (a rules file written once goes
stale) was already answered by D10. Rejected from the review: "Three Amigos" workshops (a team
ritual; the owner works alone, D12 is the solo form) and three independent UX evaluators (3×
Opus cost; D14's refuter is the cheaper form).

Builder-check points decided by the author (owner may override):

| # | Point | Decision |
|---|---|---|
| A1 | DOMAIN.md vs a later spec disagree | Senior QA reports a `CONFLICT` finding, never BLOCKING; the owner rules. `fix-loop.md` adjudication may **not** overrule an approved DOMAIN.md rule without the owner |
| A2 | Script or prose | A `domain-lint` script checks the deterministic parts (status line, rule IDs unique, exactly one source label per rule) on the house exit contract 0/1/3/4. Judgement stays with the agent |
| A3 | Who decides N/A / lane / app start | The main session, before dispatch, via `detect-app-target` and the device states in `live-app-check.md`. It starts the app and opens the one headed browser window; the agent reuses that window and never closes it |
| A4 | Re-run scope after BLOCKING | The rules that failed **plus** the rules touched by the fix diff `<SHA>..HEAD`. The BLOCKING line records `@ <sha>` |
| A5 | Dropped | `anti-ai-slop.md` from the UX pass (taste, not usability); `hooks/session-start.sh` from the release files (an agent, no new route) |
| A6 | Vault playbook | Kept as a draft input, labelled `[owner: <vault note>]` |

### Prior-art verdict: DELTA

Exists and is reused, not rebuilt: Playwright MCP and mobile-mcp (driving), `detect-app-target` +
`skills/_shared/live-app-check.md` (lane detection, device states, `not run` rule), axe-core
(accessibility), `skills/gaspol-verify/rules/anti-ai-slop.md`, `ui-ux-pro-max` (UX guidelines,
soft-referenced), `gaspol-research` (Firecrawl + `notebooklm`), the refuter pattern of
`gaspol-review` Step 2.5, `skills/_shared/fix-loop.md`.
The delta built here: **a judge that reads a written domain contract**, and the contract format.

### Part A — `docs/qa/DOMAIN.md`, the domain contract

One file per target project, committed in that project's repo. Format stated once in
`skills/_shared/domain-file.md`. Sections:

1. **Business flows** — numbered steps, each with an ID (`FLOW-03`).
2. **Roles and permissions** — a role × action table.
3. **States and transitions** — allowed transitions and explicitly forbidden ones
   (e.g. `draft → approved` without `submitted` is forbidden).
4. **Calculation and limit rules** — money, stock, dates, input bounds.
5. **Domain UX standards** — e.g. a cashier screen usable one-handed, touch targets ≥ 44px.

Every rule carries an ID (`RULE-12`) and **one source label**: `[industry: <url>]`,
`[project: <file>]` or `[owner]`. A rule with no source label is invalid.

The file carries a status line: `status: draft` or `status: approved — <date>`.

**How a draft is produced:**

1. Invoke `gaspol-research` with the project's domain as topic (e.g. "multi-branch POS: returns,
   cash shift, discount authorisation"). That skill already uses Firecrawl to find and read sources
   and `notebooklm ask` to synthesise with citations, and already has **no** fallback to
   `WebSearch`; a missing or unauthenticated tool is `research-tools: UNKNOWN` → STOP and ask.
   No second research path is built.
2. Merge with the spec, the project CLAUDE.md, the code (routes, guards, validators, status enums)
   and the vault playbook for the domain when one exists (`30-Knowledge/playbook-*`,
   `30-Knowledge/capabilities/`).
3. Industry practice contradicts the project's spec or code → ask the owner via `AskUserQuestion`.
   The project's decision wins; the rule is written with `[owner]` and the reason.
4. Owner approves through `AskUserQuestion`. Until `status: approved`, no rule in the file may
   produce a BLOCKING finding.

**Security rail (unchanged from `gaspol-research`, restated because it matters here):** NotebookLM
is an external service. Only **public URLs** are added as sources. The project's spec, code,
DOMAIN.md and any client data are never uploaded to it.

**Where the draft is triggered:**

- `gaspol-brainstorm` Phase 0, architectural path, when `docs/qa/DOMAIN.md` is absent in the target
  project: offer to draft it (`AskUserQuestion`). Research takes ~20 minutes; at the start of a
  ticket that is acceptable, at the end it holds the merge.
- `gaspol-finish` Step 2b fallback when the file is still absent at finish time.

### Part B — the Senior QA agent and its protocol

`agents/senior-qa.md`: `model: opus`, `effort: high`, `model-tier: judge`. Dispatched fresh, with no
conversation context, given: DOMAIN.md path, spec path, `BASE..HEAD`, app lane from
`detect-app-target`. Protocol stated once in `skills/_shared/senior-qa.md`.

Steps:

1. Read DOMAIN.md, the spec and the branch diff. Select the flows and rules the diff touches.
2. For each touched rule, derive cases: happy path, boundary values, forbidden role, skipped
   state, empty or malformed input.
3. Drive the running app through the lane in `live-app-check.md`: Playwright MCP for web,
   mobile-mcp for mobile. No device or app not startable → `not run`, never a pass. Browser rules
   from the owner's global instructions apply: one headed window, never closed and reopened,
   max 2 runs.
4. UX pass on every screen touched: axe-core, Nielsen's 10 heuristics, and the DOMAIN.md UX
   standards. Severity 0–4.
5. Every finding carries: rule ID (or `ORACLE-<kind>`), steps to reproduce, expected vs actual,
   screenshot path. A finding without a screenshot, or without a rule or oracle ID, is dropped.
6. List new behaviour in the diff that no rule covers, and propose rules for it (D10).
7. Consistency oracles (D13): history, product, comparable products, standards, purpose →
   `ORACLE-<kind>` findings, advisory.
8. Return the verified cases for every touched rule that passed, in the shape the Part D writer
   consumes.

UX severity 4 goes to the refuter like a business finding (D14).

**Refutation:** every BLOCKING business finding goes to one refuter (the `gaspol-review` Step 2.5
pattern, Opus). Refuted → dropped. Could not be checked → kept (fail-safe).

### Part C — the finish step and ledger states

`gaspol-finish` gains **Step 2b**, between Step 2 (plan-verifier) and Step 3 (Tier 1 review).
Named 2b so the four mandatory step numbers that `test-finish-fix-loop.sh` pins do not shift.

Ledger lines (reason after the dash is mandatory, an empty one is refused):

| Line | Meaning |
|---|---|
| `senior-qa: PASS @ <sha>` | ran, no surviving BLOCKING finding |
| `senior-qa: BLOCKING @ <sha> — RULE-12, RULE-07` | back to fixing, bounded by `fix-loop.md`; re-run covers the failed rules plus rules touched by `<sha>..HEAD` (A4) |
| `senior-qa: not run — <reason>` | lane could not run, no app surface, mobile-mcp missing, DOMAIN.md absent and creation declined, or DOMAIN.md not approved |
| `senior-qa: N/A — <reason>` | no user-visible or business behaviour changed (docs, config, a skills repo) |

`PASS @ <sha>` is reused only when the sha equals `git rev-parse HEAD` and the tree is clean — the
IDS-21 single-owner rule. UX findings severity 3–4 are appended to `## Utang terbuka` with their
screenshot path.

### Files

| File | Action |
|---|---|
| `agents/senior-qa.md` | new |
| `skills/_shared/senior-qa.md` | new — protocol, finding format, ledger states |
| `skills/_shared/domain-file.md` | new — DOMAIN.md format, the draft procedure, the update procedure |
| `skills/gaspol-verify/scripts/domain-lint` | new — A2, exit 0 ok / 1 BLOCKING / 3 UNKNOWN / 4 no DOMAIN.md |
| `skills/gaspol-finish/SKILL.md` | Step 2b, short (body at 17,448 bytes, target 18,000) — detail in references |
| `skills/gaspol-brainstorm/SKILL.md` | Phase 0 trigger line + Phase 6 `## Domain rules touched` (D12) (body at 17,640 bytes) |
| `skills/gaspol-plan/SKILL.md` | copy touched rules into phase Verification (D12) (body at 17,928 bytes) |
| `skills/_shared/domain-specs.md` + `skills/_shared/domain-spec-writer-prompt.md` | new — Part D conventions and the exec-tier writer prompt |
| `tests/ticket-scripts/test-senior-qa*.sh` | new — pin the gate, the ledger states, the public-URL rail |
| `CLAUDE.md`, `.claude-plugin/plugin.json`, README, gaspol-one `marketplace.json` | release 1.35.0 notes |

### Data Integration Map

| Component | Data Source | Existing? | Notes |
|---|---|---|---|
| Domain rules | `docs/qa/DOMAIN.md` in the target project | new | format in `domain-file.md` |
| Industry best practice | `gaspol-research` (Firecrawl + `notebooklm`) | yes | public URLs only |
| Domain playbook | vault `30-Knowledge/playbook-*` | yes | soft — absent vault is not a failure |
| App lane | `detect-app-target` + `live-app-check.md` | yes | |
| Browser driving | Playwright MCP | yes | |
| Mobile driving | mobile-mcp | **no — new soft dependency** | D9; absent → mobile flows `not run` |
| Accessibility | axe-core injected through Playwright MCP | **to verify in plan** | injection path not yet proven |
| Refuter | `gaspol-review` Step 2.5 pattern | yes | |

### Accepted costs

- **Model judgement, not a guarantee.** A rule not written in DOMAIN.md is never checked.
- **One extra Opus pass per ticket**, plus a ~20-minute research the first time per project.
- **DOMAIN.md quality is bounded by the research.** The owner is the final approver.
- **Step 2b gets longer** (D11): it runs the domain suite, then QA, then the writer. A project
  without `@playwright/test` needs it added once.
- **A generated test can still assert the wrong thing.** It is written from QA's verified cases and
  must assert an expected value, but no mutation testing proves it would fail on a real bug.

### Part D — permanent domain tests (D11)

- Location in the target project: `tests/e2e/domain/<rule-id-lowercase>.spec.ts` (web) and
  `.maestro/domain/<rule-id-lowercase>.yaml` (mobile). The test title carries `@RULE-<n>`.
- Writer: one Sonnet implementer (`model-tier: exec`) per Step 2b run, given QA's **verified**
  cases only (steps, locators seen, expected values). It writes the files, runs them against the
  running app, and every file must pass before it is committed. A test whose only assertion is
  visibility is refused: each must assert the rule's expected value.
- Runner rules (owner's global instructions): `workers: 1`, `retries: 0`, headed, the one browser
  window reused through `connectOverCDP`, max 2 runs.
- No Playwright Test runner in the project (`@playwright/test` absent) → offer to add it via
  `AskUserQuestion`; declined → `domain-specs: not written — <reason>`.
- A later change to a spec's **expected value** is a business bug until the owner approves it —
  never "healed" silently.
- Traceability: `domain-lint --coverage <tests-dir>` prints `rule-coverage: <n>/<m>` and the ids of
  approved rules with no test. Informational, never BLOCKING.
- Step 2b runs the existing domain suite deterministically **before** dispatching Senior QA; a red
  domain test is BLOCKING (`senior-qa: BLOCKING @ <sha> — regression <RULE-ids>`).

### Not in scope

Playwright Test Agents (planner/generator/healer) themselves, Stryker mutation testing, monocart E2E
coverage, visual regression (`toHaveScreenshot`, BackstopJS), Lighthouse CI.
