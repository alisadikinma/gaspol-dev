---
name: gaspol-finish
description: "Use when implementation is complete, all tests pass, and you need to decide how to integrate the work."
---

# Finishing a Development Branch

## Core Principle

Verify first. Sync docs. Then present options. Never skip the verification chain.

Finishing is not just merging. It is the final quality gate that ensures the work is correct, documented, and safely integrated. Rushing this step is how bugs reach production.

---

## When to Use

- Implementation is complete
- All tests pass locally
- You need to decide: merge, PR, keep, or discard
- You're done working on a feature branch or worktree

## When NOT to Use

- Tests are still failing (fix them first)
- Implementation is partial (finish the work first)
- You haven't verified the work (run gaspol-verify first)

---

## Pre-Finish Verification Chain (MANDATORY)

Before presenting any options, complete this chain **in order, all four steps**. Do not skip
steps. None of the four is optional or conditional on the diff's contents.

One further check — the built-in `/security-review` — is **offered** after
step 4 rather than run automatically. See *The Offers* below.

Read `references/offers.md` when you need the rationale or command detail this file omits (Step 0 history, `/security-review` rationale, the mutation-harness rule, Option 2-4 commands, Post-Finish Summary).


### Step 1: Run gaspol-verify (all 4 layers)

Invoke `gaspol-verify` now. This step is the only owner of the full suite: `gaspol-execute` and
`gaspol-auto` hand off here and run no end-of-ticket gate of their own (IDS-21).

After a pass, append `verified: PASS @ \`<sha>\`` to the ledger `## Log` (SHA from
`git rev-parse HEAD`, always backticked, per the v1.29.2 convention).

**Reuse on a later entry** (for example after `[Nanti]`): a recorded line is reused ONLY when its
`<sha>` equals `git rev-parse HEAD` AND `git status --porcelain` prints nothing. Same SHA means
the code is byte-identical to what was verified, so a second run proves nothing new and costs a
full suite. Read the line from the ledger; never accept it from memory. A missing or unreadable
ledger, a different SHA, a dirty tree, or a line whose SHA is unbackticked or garbled all count as
no line: run it again. A reuse writes `verified: reused @ \`<sha>\`` to the Log, so nothing is
skipped silently.

### Step 2: Run plan-verifier agent BLOCKING (step-level, evidence-based, spot-check 3 random FOUND items)

**The one conditional gate in this chain.** `plan-verifier` audits the implementation against
a plan; with no plan, there is nothing to audit against and the agent — an Opus, step-level
pass — returns nothing for real cost. Skip it **only when the branch provably references no
plan**: no `**Plan:**` header in a ledger for this branch, **and** no `docs/plans/*-plan.md`
touched by the diff. Provably absent, not "looks like it doesn't need one".

When you skip it, record `plan-verifier: skipped — no plan referenced by this branch` in the
ledger and continue. A silent omission is indistinguishable from a gate that ran and passed.

After a CLEAN verdict, append `plan-verifier: CLEAN @ \`<sha>\`` to the ledger `## Log`. The reuse
rule is Step 1's, unchanged: reuse a recorded verdict only when its `<sha>` equals
`git rev-parse HEAD` and `git status --porcelain` is empty, read from the ledger and never from
memory; anything else dispatches the agent again. A reused verdict still gets the 3-item
spot-check below. Dispatch the upgraded `plan-verifier` agent (step-level, evidence-based) to
audit the implementation against the plan. See `agents/plan-verifier.md`.

A `plan-verifier` re-run after a fix reads `<SHA>..HEAD` only, where `<SHA>` is the HEAD the
previous verdict audited — see The Fix Loop and `skills/_shared/fix-loop.md`.

**This step is BLOCKING.** You CANNOT present merge/PR options until the verdict is `CLEAN`.

Input:
- Plan file path (from `docs/plans/YYYY-MM-DD-<TICKET>-<topic>-plan.md`)
- Base SHA and HEAD SHA (diff scope)

Output — if verdict is:
- **CLEAN** — all items FOUND with code evidence, 0 placeholders → proceed to Step 2b
- **BLOCKING** — MISSING > 0 OR unapproved PARTIAL > 0 OR placeholders > 0 → STOP

For BLOCKING, use AskUserQuestion to present per-issue resolution:
- Per MISSING item: `[Implement now]` / `[Defer with ADR capture]` / `[Remove from plan]`
- Per PARTIAL item: `[Complete implementation]` / `[Accept as-is with documented gap]`
- Per DIVERGED item: `[Revert to plan]` / `[Update plan to match implementation with justification]`
- Per placeholder: `[Implement real source]` / `[Explicit user approval to ship with placeholder]`

**Anti-hallucination spot-check (mandatory):** After plan-verifier reports, sample 3 random FOUND items and Read the quoted file:line to verify quote accuracy. Fabricated quotes → auto-downgrade to MISSING + re-evaluate verdict.

If no plan exists (ad-hoc implementation), skip this step with documented reason.

**If plan-verifier returned BLOCKING**, return to execute/fix the issues, then re-run
plan-verifier. Do NOT proceed to Step 3 — don't waste a review pass on code that's about to
change. **The re-run is bounded and scoped — see The Fix Loop below.**

### Step 2b: Run gaspol-qa -- BLOCKING on a surviving finding

Part of the chain, between Step 2 and Step 3. Invoke `gaspol-qa` and read its final `senior-qa:` ledger line.

- `senior-qa: PASS @ <sha>` — continue to Step 3. Reuse a recorded PASS only when its `<sha>` equals `git rev-parse HEAD` and `git status --porcelain` prints nothing; otherwise run `gaspol-qa` again.
- `senior-qa: N/A — <reason>` or `senior-qa: not run — <reason>` — continue to Step 3. A not-run is recorded, never counted as passed.
- `senior-qa: BLOCKING @ <sha> — <ids>` (also `— regression <ids>` and `— regression <ids>; <ids>`) — back to fixing via `skills/_shared/fix-loop.md`; do not proceed to Step 3. Re-run Step 2b after the fix.

### Step 3: Run gaspol-review AT TIER 1 -- BLOCKING on any surviving Critical finding

**Skip this step when Step 2 returned CLEAN for the current HEAD and the user did not ask for a
review.** `plan-verifier` has already read the whole diff against the spec and the plan; a second
reader of the same diff spends a full agent pass on overlap. Record
`gaspol-review: skipped — plan-verifier CLEAN @ \`<sha>\`` in the ledger. This step is mandatory
when Step 2 was skipped because there is no plan (nothing else read the diff) or when the user asks.

Otherwise run `gaspol-review`, dispatched at **Tier 1** per its own Step 2 tiered-dispatch table
(`skills/gaspol-review/SKILL.md`): Tier 0 (`agents/code-reviewer.md`, 1 call) plus the
`plan-artifact-reviewer.md` lane (2 agent calls total, run concurrently). `gaspol-finish` is one
of the two named Tier 1 triggers in that table — do NOT escalate to Tier 2 from this call site;
Tier 2 stays opt-in (contested finding or explicit user request), not part of this mandatory
chain.

Findings must clear gaspol-review's own Step 2.5 adversarial refutation before they count.

**This step is BLOCKING.** Any surviving (post-refutation, CONFIRMED or unverifiable) Critical
finding STOPS the chain here.

- If plan-verifier (Step 2) is BLOCKING, return to execute/fix first — don't waste a review pass
  on code that's about to change.
- If gaspol-review (this step) is BLOCKING, fix and re-run gaspol-review before proceeding. Do
  not proceed to Step 4 until it is clean.

### Step 4: Run gaspol-sync-docs (update CLAUDE.md) -- evidence-gated

Update CLAUDE.md and any other documentation with changes from this work.

If the branch made a **structural change** — added, removed, or renamed anything under
`skills/`, `agents/`, `hooks/`, or `scripts/`, or altered a routing table, a chain step,
or a documented command — then **CLAUDE.md must appear in the branch diff**:

```bash
git diff --name-only <BASE>..HEAD | grep -q '^CLAUDE.md$'
```

If that check fails on a structural change, Step 4 is NOT complete: run `gaspol-sync-docs`
for real, then re-check. Only a branch with no structural change may record Step 4 as
"no doc-visible change", and it must say which — never a bare COMPLETED.

## The Offers — presented after step 4, in ONE AskUserQuestion

A check that used to be a mandatory chain step is now offered, via one `AskUserQuestion`
with options:

```text
[Jalankan /security-review]  [Lewati]
```

**Declining records nothing.** No ledger line, no reason demanded (IDS-17). That is a real
reduction — a skipped review leaves no trace anywhere — and it is recorded here rather than
discovered later.

**Unchanged when it IS run:** a finding still BLOCKS. Resolve via AskUserQuestion —
`[Fix now]` / `[Accept risk with documented reason]` — before any merge option is offered.
Never present merge options with an unresolved security finding.
If the command is unavailable, say so
and walk the same ground by hand (secrets in source, unparameterized queries, missing server-side
authz, XSS sinks, CSRF); **never record it as passed when it did not run.**


### The Fix Loop — every BLOCKING gate in this chain is bounded

**Canonical rule: [skills/_shared/fix-loop.md](../_shared/fix-loop.md).** `gaspol-parallel`
applies it per task; this chain applies it per gate. Read it there — it is stated once so the
two cannot drift.

What it means at each of the gates above:

- **The round cap applies per gate.** A round is one fix plus one scoped re-review. Early
  rounds resume the fixer that already has the context; later ones dispatch fresh, one model
  tier above. The final round **adjudicates** the still-open findings against the plan and
  continues — stop and ask the user only when every path forward is a guess. **The cap's number
  is deliberately not repeated here**: a constant copied into two skills is a constant that will
  disagree with itself, which is the same defect as the duplicated knowledge pipeline IDS-8
  removed. Read it in the shared file.
- **When a gate returns BLOCKING, record the SHA that verdict saw** — the HEAD it actually
  audited. Whatever re-runs a gate scopes to that SHA: the re-review reads `<SHA>..HEAD`, the
  fix diff and nothing else. Re-auditing the whole branch after every fix is how IDS-8's chain
  reached roughly eleven agent dispatches.
- **Cheap before expensive, every round.** `gaspol-verify` Layer 1's deterministic checks run
  again before each fix round's dispatch — before dispatching any agent. Adding an exemption to a gate means adding its attack row to the mutation harness
  **first**, and watching it fail. In THIS repository that harness is
  `tests/ticket-scripts/test-gate-mutations.sh`. **Never go looking for a checker to run** — a
  repository's extra checks belong in the plan's declared verification commands or named
  literally in its own `CLAUDE.md`, where a human wrote them down; discovering and executing an
  arbitrary script out of the working repository is not a check, it is running someone else's
  code on their say-so.

**The bound shortens rounds, never the chain.** All four mandatory steps stay.

### Verify Chain Complete

All four mandatory steps must be completed (or explicitly skipped with a documented reason)
before proceeding. The two offers are recorded as taken or declined; declining is not a skip
that needs justifying.

```
Verification Chain Status:
[x] Step 1 gaspol-verify: PASSED (run this pass, or reused: ledger line at this HEAD, clean tree)
[x] Step 2 Plan verifier: CLEAN (BLOCKING gate passed) (or: no plan exists, documented skip)
[x] Step 2b gaspol-qa: PASS (or N/A / not run, reason named)
[x] Step 3 gaspol-review (Tier 1): CLEAN (BLOCKING gate passed, 0 surviving Critical findings)
[x] Step 4 gaspol-sync-docs: COMPLETED (or: no structural change, named)

Offers:
[ ] /security-review: declined  (or: RUN — PASSED / RUN — findings resolved)
```

**If plan-verifier (step 2) returned BLOCKING**, the chain is incomplete. Do NOT present options.
Return to execute/fix the issues, then re-run from Step 2.

**If gaspol-review (step 3) is BLOCKING**, the chain is incomplete. Fix, re-run gaspol-review, and
do not proceed to step 4 until clean.

---

## Determine Base Branch

Before presenting options, identify the correct base branch:

```bash
# Check if the branch tracks a remote
git rev-parse --abbrev-ref @{upstream} 2>/dev/null

# Check the likely base branch
git log --oneline --merges -1  # recent merge from?
git merge-base main HEAD       # divergence point from main
```

Common base branches:
- `main` -- for feature branches
- `develop` -- for projects using gitflow
- Parent feature branch -- for sub-feature branches

---

## Present Options

After the verification chain passes, use the **AskUserQuestion** tool (MANDATORY) to present exactly these 4 options as an interactive popup modal:

### Option 1: Merge Locally

Merge the feature branch into the base branch locally.

```bash
# Switch to base branch
git checkout main

# Merge feature branch
git merge feature/my-feature --no-ff

# Verify tests still pass after merge. DERIVE the command -- never assume npm.
# detect-stack prints "<level>: <command>" lines for whatever this project
# actually is; run the unit line. No stack markers -> use the commands the plan
# declared, and say so explicitly rather than skipping the run.
skills/gaspol-execute/scripts/detect-stack .

# Delete feature branch
git branch -d feature/my-feature

# Remove the worktree if one was created by gaspol-worktree (AFTER merge is confirmed)
git worktree remove .worktrees/my-feature 2>/dev/null || true
```

**Use when:** Small changes, sole developer, no review needed.

**Merging is not publishing.** A local merge leaves the work on this machine only.
Before reporting the branch as shipped:

```bash
git push origin main
```

If this repository is a Claude Code **plugin**, pushing still is not enough -- the
installed copy is a cached version, not the checkout:

```bash
claude plugin marketplace update <marketplace>
claude plugin update <plugin>@<marketplace>   # the full id; the bare name fails
                                              # with: Plugin "<name>" not found
```

Restart Claude Code afterwards; an updated plugin does not take effect in the
running session. Skipping this is how a merged, tagged, correct version sits inert
while the repo claims it shipped.

### Option 2: Push and Create PR

Push the branch to remote and create a pull request.


### Option 3: Keep As-Is

Leave the branch and worktree in place. Continue work later.


### Option 4: Discard

Delete all work on this branch. This is destructive and irreversible.

**Requires explicit confirmation:** The user must type "discard" to confirm.


---

## Close the Ledger (after the chosen option is executed)

The per-ticket ledger `.gaspol/progress/PROGRESS-<TICKET>.md` is created by
`gaspol-plan` and ticked by `gaspol-execute` / `gaspol-parallel` after every phase.
**Nothing closed it.** It is gitignored, so a stale one never shows up in
`git status` and never gets noticed -- ledgers from finished tickets pile up
carrying a cursor that still claims work is in flight.

Finish owns the end of that lifecycle:

1. Append a final `## Log` line recording the outcome, ending with the cursor
   `— NEXT: DONE`. State which option was taken and the merge/PR reference, e.g.
   `— merged to main as <sha> — NEXT: DONE`. If the branch was kept or discarded,
   say that instead -- a truthful cursor beats a tidy one.
2. Confirm every `## Checklist` line is `[x]` or `[~]`. A `[ ]` or `[>]` left at
   finish time means the work is not actually done, or the ledger lied during
   execution. Either way, resolve it before claiming completion -- do not tick it
   silently to make the file look finished.
3. Surface any OTHER ledger still open, so the pile is visible rather than growing:

```bash
skills/gaspol-execute/scripts/scan-active-ledgers .gaspol/progress
```

   It prints one basename per ledger whose last `NEXT:` marker is not `DONE`.
   Empty output means nothing else is in flight. Report what it prints; do not
   act on other tickets' ledgers from here.

## Post-Finish Summary

After executing the chosen option, provide a summary.


---

## Red Flags

1. **Never merge with failing tests** -- Fix the tests first. No exceptions.
2. **Never skip the verification chain** -- verify, plan-check, review (Tier 1), sync-docs. All four mandatory steps, and never record an offer that was declined as one that passed.
3. **Never force-push without explicit user request** -- Force-push rewrites history and can destroy others' work.
4. **Never merge without knowing the base branch** -- Merging into the wrong branch causes cascading problems.
5. **Never discard without typed confirmation** -- Accidental discards destroy work permanently.
6. **Never clean up worktree before confirming the merge succeeded** -- If the merge fails, you need the worktree to fix it.

---

## Integration with Other Skills

| Skill | Interaction |
|-------|-------------|
| `gaspol-verify` | Step 1 of verification chain |
| `plan-verifier` agent | Step-level evidence-based BLOCKING audit (Step 2 of chain) |
| `gaspol-review` | Tier 1 dispatch, BLOCKING on surviving Critical findings (Step 3 of chain) |
| `/security-review` (CLI built-in) | **Offered** after step 4, not a chain step; declining records nothing; when run, gates on any finding |
| `gaspol-sync-docs` | Step 4 of verification chain |
| `gaspol-execute` | Presents the finish offer ([_shared/finish-offer.md](../_shared/finish-offer.md)) — reaching this skill is the user's choice, not automatic |
| `gaspol-tdd` | Tests must pass before finishing |
| `gaspol-worktree` | Created the isolated workspace upstream; finish owns teardown — `git worktree remove` runs here AFTER the merge/PR decision, never before |
| `gaspol-adr` | Capture ADRs for deferred MISSING items and DIVERGED items |
