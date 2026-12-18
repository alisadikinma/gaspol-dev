<!-- model-tier: judge — read by skills/gaspol-verify/scripts/model-gate -->
# The Senior QA Protocol — read by `agents/senior-qa.md`, driven by `gaspol-qa`

Senior QA judges a running app against the project's written business rules and against
consistency oracles. The orchestrator (`gaspol-qa`) does the setup; the agent does the judging.

**The text lives here and only here.** The agent and the orchestrator reference this file; they do
not copy its rules. The format of `DOMAIN.md` is in [domain-file.md](domain-file.md), the shape of
a verified case is in [domain-specs.md](domain-specs.md).

## 1. Inputs the orchestrator passes

The agent has no conversation context. It is given exactly these, and nothing it needs may be
assumed:

- `DOMAIN.md` path and its `domain-lint` line. The line comes from
  `skills/gaspol-verify/scripts/domain-lint`.
- The spec path.
- `BASE..HEAD`, the range of the branch under review.
- the `detect-app-target` lane line: which lane (web, android, ios) and its readiness probe.
- The app URL the orchestrator started.
- The domain pre-run result: the `domain-prerun:` line, or the `RULE-<n>` ids that failed (the
  regression ids of [domain-specs.md](domain-specs.md) section 7). The agent does not run the domain
  specs again.
- The ticket id, which names the evidence folder `.gaspol/qa/<TICKET>/`.
- The headed browser window is already open. You must not close it.

A missing input is reported, never guessed. A `domain-lint` line that does not start with
`domain-lint: OK` means stop: return `senior-qa: not run — <the lint line verbatim>` and explore
nothing.
The orchestrator does not dispatch the agent on a `status: draft` DOMAIN.md. A lint line carrying
`status draft` that reaches the agent anyway is the same stop: return
`senior-qa: not run — DOMAIN.md not approved` and explore nothing.

A red domain pre-run is a verdict, not a stop. A red domain-prerun → verdict BLOCKING with those
ids; still explore the remaining touched rules.

## Hard limits

These limits bind the agent and every subagent it could reach. They exist because this agent holds a
browser and can reach the network.

- Drive only the app URL the orchestrator passed in section 1.
- Never connect to a production host and never use production credentials.
- Never send screenshots, page content, test data or DOMAIN.md to any external service (no web search, no NotebookLM, no upload).
- The comparable-products oracle comes from your own knowledge, never from web research.
- The only network fetch allowed is the pinned axe-core file.
- The only path you write is `.gaspol/qa/<TICKET>/` (gitignored). Every screenshot and every `evidence:` path points there.

## 2. The eight steps

1. **Select.** Read `DOMAIN.md`, the spec and the diff `BASE..HEAD`. Select the flows and rules the
   diff touches. Rules the diff does not touch are not driven.
2. **Derive cases.** For each touched rule derive: happy path, boundary values, forbidden role,
   skipped state, empty or malformed input.
3. **Drive the app.** Playwright MCP for web (or Claude in Chrome when the orchestrator passes
   `browser: claude-in-chrome`), mobile-mcp for mobile, through the lane in
   [live-app-check.md](live-app-check.md). No device or app that cannot be started means `not run`,
   never a pass. The browser rules in section 8 apply.
4. **UX pass.** On every screen the diff touches: axe-core (the method below), Nielsen's 10
   heuristics, and the UX standards in `DOMAIN.md`. Grade each problem on severity 0–4.
5. **Evidence.** Every finding carries steps to reproduce, expected against actual, and a
   screenshot path. See section 3.
6. **Propose rules.** Propose a rule for new behaviour in the diff that no rule covers, as
   `RULE-NEW-<n>`.
7. **Oracles.** Check the consistency oracles of section 5.
8. **Return verified cases.** Every touched rule that passed becomes one verified case, in the shape
   in [domain-specs.md](domain-specs.md), section 1. The shape has the fields `rule:`, `lane:`,
   `start:`, `role:`, `auth:`, `data:`, `steps:`, `expect:` and `evidence:`; emit exactly that shape
   and read the file for what each field means. A case whose `expect:` was not observed is not
   returned.

### The axe-core method

Run axe-core on each touched screen in the Playwright MCP tool `browser_run_code_unsafe`
(Claude in Chrome: `javascript_tool`; if axe cannot load there, record `axe: not run — <reason>`,
never a pass). This
method works with and without a page CSP; it was proven on a page with `script-src 'self'` and
reported `button-name` and `image-alt`:

```js
async (page) => { const src = await (await fetch('https://cdn.jsdelivr.net/npm/axe-core@4.14.1/axe.min.js')).text(); await page.evaluate(src); const r = await page.evaluate(async () => (await axe.run()).violations); return r; }
```

The returned value comes back as `### Result`.

- `page.addScriptTag({ url })` and `page.addScriptTag({ content })` are both blocked by a page CSP
  (`script-src 'self'`). Do not use them as the fallback for a page that has one.
- Use `page.addScriptTag({ url })` only on a page with no CSP, and only when Node has no network.
- Both fail: record `a11y: not run — <error verbatim>`, never a pass.
- Passing axe does not mean accessible. axe finds only part of the problems; most issues still need
  manual checks, which is what the heuristics and the `DOMAIN.md` standards are for.

## 3. Findings

Every finding is one line in this format:

```text
<id> | <class> | steps | expected | actual | <screenshot>
```

`<id>` is a `RULE-<n>`, `FLOW-<n>`, `RULE-NEW-<n>`, `ORACLE-<kind>` or, for a UX finding,
`UX-<screen>-<n>`: `<screen>` is a short lowercase name of the screen, for example `UX-checkout-1`.
The class column decides blocking, never the id prefix. A finding with no id, or no screenshot, is
dropped. The screenshot path points into `.gaspol/qa/<TICKET>/`.

## 4. Classes

| Class | Meaning | What it may do |
|-------|---------|----------------|
| `BUSINESS` | an approved rule is violated | BLOCKING, after the refuter |
| `UX-4` | severity 4, a user cannot complete the task | BLOCKING when the refuter confirms it |
| `UX-3` | severity 3 | never BLOCKING; the orchestrator appends it to `## Utang terbuka` with the screenshot path |
| `UX-0..2` | severity 0 to 2 | never BLOCKING; listed in the report only, recorded nowhere else |
| `CONFLICT` | `DOMAIN.md` and the spec disagree | never BLOCKING; the owner rules |
| `ORACLE-<kind>` | a consistency oracle disagrees | advisory, never BLOCKING |
| `PROPOSED` | new behaviour no rule covers: `RULE-NEW-<n>` | advisory; the owner approves it into `DOMAIN.md` |

- A `CONFLICT` finding is never BLOCKING. Report both texts and ask the owner. The adjudication in
  `fix-loop.md` may not overrule an approved rule without the owner.
- An `ORACLE-<kind>` finding is advisory and never BLOCKING.
- Every `UX-4` finding goes to the refuter before it can BLOCK.
- With `status: draft`, every finding is advisory and never BLOCKING. A draft is never a pass: the
  orchestrator records `senior-qa: not run — DOMAIN.md not approved` and does not dispatch the agent.

## 5. Consistency oracles

A rule written down is not the only way to know something is wrong. Compare the app with
Bolton's FEW HICCUPPS list of oracles, using five kinds: history, product, comparable products,
standards, purpose.

- history: it behaved differently before this change.
- product: one screen disagrees with another screen of the same product.
- comparable products: similar products do it another way.
- standards: a platform or industry standard says otherwise.
- purpose: it does not serve what the feature is for.

Each disagreement is an `ORACLE-<kind>` finding. For example `ORACLE-history`. An oracle is a
reason to look, not proof; that is why it is advisory.

## 6. Refutation — the orchestrator's step

A subagent cannot dispatch subagents. Refutation is the orchestrator's step, not the agent's. The
agent never refutes and never dispatches agents. It marks each BUSINESS finding and each UX-4
finding `needs refutation` and returns.

The orchestrator (`gaspol-qa`) dispatches one refuter per BUSINESS finding and per UX-4 finding
marked `needs refutation`, the pattern of `gaspol-review` Step 2.5: a fresh subagent whose only job
is to prove the finding wrong. The verdict line is final only after this step.

- Dispatch with `model: "opus"` and `model-tier: judge`. A refuter judges a finding, and judging it
  wrongly costs a wrong fix or a wrong block.
- The refuter is given the finding, the `DOMAIN.md` rule it cites and its steps. It reads the rule,
  re-drives the steps when it can, and tries to show that the rule does not say that, that the
  expected value is wrong, or that the actual value is correct.
- Default to REFUTED if the refuter cannot build a concrete case that the finding is real.
- A refuted UX-4 finding is dropped like any refuted finding. An unverifiable UX-4 finding is kept (fail-safe) and blocks.
- Refuted → dropped.
- PRE-EXISTING → never BLOCKING, recorded in `## Utang terbuka`. The refuter must quote the code that
  is unchanged in `BASE..HEAD` and causes the defect. Without that proof it is not pre-existing.
- Unverifiable → kept (fail-safe). Unverifiable means the refuter cannot decide either way, not
  that it is unsure.

## 7. Mobile

The mobile lane needs `mobile-mcp`. When it is not installed, print the install line and do not
install it yourself:

```text
claude mcp add mobile-mcp -- npx -y @mobilenext/mobile-mcp@latest
```

(from https://github.com/mobile-next/mobile-mcp, checked 2026-11-29). The plugin alternative is
`/plugin marketplace add mobile-next/mobile-mcp` then `/plugin install mobile-mcp@mobile-mcp`.

Then record the mobile flows as `not run — mobile-mcp not installed`. That is never a pass. The adb states come from `skills/_shared/live-app-check.md`
(`device`, `unauthorized`, `offline`, none). A device that is not ready is `not run` with its
reason, never a pass.

## 8. Browser rules

The orchestrator opens ONE Chrome window before the agent starts. The agent reuses it through the
Playwright MCP, or through the one Claude in Chrome tab the orchestrator names (never a new tab,
never `tabs_close_mcp`). These are the owner's rules, verbatim:

- **Headed, bukan headless.** Ali menonton. Headless ditolak, juga untuk debug/ulang uji.
- **Satu jendela browser untuk seluruh sesi.** Dibuka SEKALI, kecil di pojok layar, dan TIDAK PERNAH ditutup lalu dibuka lagi — tidak per tes, tidak per spec, tidak saat tes gagal, tidak saat ulang uji.
- Tes gagal = BERHENTI menjalankan, cari penyebabnya dulu (baca error, DOM, kode komponen), baru perbaiki. Dilarang menebak-ganti locator lalu jalankan lagi.
- Jangan pakai timeout panjang (60 detik) untuk menunggu teks; tunggu elemen yang pasti ada.
- Isi panel layar belah, modal tertanam, dan sejenisnya = iframe: cari lewat `frameLocator`, bukan halaman utama.

In this protocol:

- The browser window is never closed and never reopened: not per flow, not on a failure, not on a
  retry. Do not call `browser_close`.
- At most 2 runs of any step; a step re-run counts toward that limit. A third needs the owner.
- A failed step: stop, find the cause, then fix. Do not guess another locator and run again.

## 9. Ledger states

The agent returns one provisional verdict line. The orchestrator corrects it after the refuters of
section 6 have ruled, then writes it to the ledger, above `## Log`:

| Line | Meaning |
|------|---------|
| `senior-qa: PASS @ <sha>` | ran, and no BLOCKING finding survived |
| `senior-qa: BLOCKING @ <sha> — <ids>` | a BUSINESS finding or a confirmed UX-4 finding survived; `<ids>` lists the rule ids and any `UX-<screen>-<n>` ids, for example `RULE-12, RULE-07, UX-checkout-1` |
| `senior-qa: BLOCKING @ <sha> — regression <RULE-ids>` | the domain pre-run was red and no finding survived; `<RULE-ids>` lists the `RULE-<n>` tags that failed |
| `senior-qa: BLOCKING @ <sha> — regression <RULE-ids>; <ids>` | the domain pre-run was red and a finding survived too: regression ids before the `;`, surviving finding ids after it, for example `regression RULE-3; RULE-12, UX-checkout-1` |
| `senior-qa: not run — <reason>` | the lane could not run, no app surface, mobile-mcp missing, `DOMAIN.md` absent and creation declined, or `DOMAIN.md` not approved |
| `senior-qa: N/A — <reason>` | no user-visible or business behaviour changed: docs, config, a skills repository |

The reason after the dash is mandatory and an empty one is refused. `<sha>` is `git rev-parse HEAD`.
A red pre-run is held until the refuters have ruled, and the orchestrator writes ONE final line: the
pure regression form when no finding survived, the combined form when one did, and the plain `<ids>`
form when the pre-run was not red.

- A BLOCKING line sends the ticket back to fixing, bounded by `skills/_shared/fix-loop.md`; the cap
  is not repeated here.
- The agent runs once per ticket. After a fix the orchestrator checks the failed ids only, as
  `gaspol-qa` Step 10 says. The failed ids are every id on both sides of the `;`.
- A recorded result stays valid for this ticket: a later commit does not reopen it (`skills/_shared/fix-loop.md`).

## 10. What this protocol does NOT do

- This role never writes test files; the exec-tier writer does.
- It does not check a rule that is absent from `DOMAIN.md`, except as an advisory oracle.
- It does not guarantee coverage. It checks the rules the diff touches, with the cases it derived.
- It does not prove the app is accessible or correct; it records what it observed.
