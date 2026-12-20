---
name: gaspol-finish
description: "Use when implementation is complete, all tests pass, and you need to decide how to integrate the work."
---

# Finishing a Development Branch

## Core Principle

Verify first. Sync docs. Then present options. Never skip the verification chain.

Finishing is the final quality gate, not just a merge.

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
Step 2b (`gaspol-qa`) is also mandatory; it is numbered 2b so the four step numbers stay fixed.

**Collect, then fix once.** Steps 2, 2b and 3 read the same code. Do not fix between them: put
every finding in one list. Then run one fix batch, then Step 4, then the Final Run. A BLOCKING
verdict blocks the **merge options**, not the next step.

**Every expensive gate is counted per ticket.** Immediately before it starts, run the matching
`spend`. With no ticket, use the branch name with `/` replaced by `-`.

```bash
: "${CLAUDE_PLUGIN_ROOT:?set by Claude Code}"
"$CLAUDE_PLUGIN_ROOT/skills/gaspol-finish/scripts/gate-budget" spend <TICKET> plan-verifier
```

Gate names: `spend <TICKET> plan-verifier` (Step 2), `spend <TICKET> senior-qa` (inside
`gaspol-qa`), `spend <TICKET> review` (Step 3), `spend <TICKET> fix-round` (each round) and
`spend <TICKET> full-suite` (the Final Run).

- exit 0: run the gate.
- exit 1: **do not run it.** Use its recorded result, or record `not run — budget used`, and go on.
- exit 3 is UNKNOWN: STOP and ask.

Only an explicit owner request for one more run permits `--owner "<their words>"`. Never offer it
and never write it on your own. When the owner says stop, obey `skills/_shared/fix-loop.md`.

Read `references/offers.md` when you need the rationale or command detail this file omits: Step 0 history, what Steps 1 and 4 ensure, why `/security-review` left the chain, why Step 4 is evidence-gated, the mutation-harness rule, Option 2-4 commands, the Post-Finish Summary format, and the section "What Step 2 gives up". A `[Nanti]` ticket has no `plan-verifier` pass until Step 2 runs.


### Step 1: Run gaspol-verify (all 4 layers)

Invoke `gaspol-verify` now, as called from finish: Layer 1's static checks and gates, Layer 3 and
Layer 4's design audit. Its unit, build and full-suite commands wait for the Final Run. Step 2 is its Layer 2, and
Step 2b is its Live App Check. If Step 2b ends `N/A` or `not run`, do the Live App Check after it.
Do not run either one twice.

### Step 2: Run plan-verifier agent BLOCKING (step-level, evidence-based, spot-check 3 random FOUND items)

**The one conditional gate in this chain.** Skip it **only when the branch provably references no
plan**: no `**Plan:**` header in a ledger for this branch, **and** no `docs/plans/*-plan.md`
touched by the diff. Provably absent, not "looks like it doesn't need one".

When you skip it, record `plan-verifier: skipped — no plan referenced by this branch` in the
ledger and continue. A silent omission is indistinguishable from a gate that ran and passed.
Then go to Step 2b.

Dispatch the `plan-verifier` agent once, with the plan path
(`docs/plans/YYYY-MM-DD-<TICKET>-<topic>-plan.md`), base SHA and HEAD SHA. See
`agents/plan-verifier.md`. It is never dispatched again after a fix.

Record `plan-verifier: CLEAN @ \`<sha>\`` or `plan-verifier: BLOCKING @ \`<sha>\` — <items>` in the
ledger `## Log`, with the SHA it read, always backticked. Read a recorded line from the ledger and
never from memory; an unbackticked or garbled SHA counts as no line.

**This step is BLOCKING.** Put the items that block in the list, then continue to Step 2b.
**You CANNOT present merge/PR options** while one is neither closed nor ruled on. An item whose fix
is already in the plan is fixed without asking. Only a real owner decision (defer, remove from the
plan, change the spec) goes to **one grouped** AskUserQuestion, after Step 3:

- Per MISSING or DROPPED item: `[Implement now]` / `[Defer with ADR capture]` / `[Remove from plan]`
- Per placeholder: `[Implement real source]` / `[Explicit user approval to ship with placeholder]`

**Anti-hallucination spot-check (mandatory, once):** sample 3 random FOUND items and Read the quoted file:line. Fabricated quotes → auto-downgrade to MISSING.

### Step 2b: Run gaspol-qa -- BLOCKING on a surviving finding

Part of the chain, between Step 2 and Step 3. Invoke `gaspol-qa` once and read its final `senior-qa:` ledger line.

- `senior-qa: PASS @ <sha>` — continue to Step 3.
- `senior-qa: N/A — <reason>` or `senior-qa: not run — <reason>` — continue to Step 3. A not-run is recorded, never counted as passed.
- `senior-qa: BLOCKING @ <sha> — <ids>` (also `— regression <ids>` and `— regression <ids>; <ids>`) — add the ids to the list, continue to Step 3, and fix them in the batch via `skills/_shared/fix-loop.md`. After the fix, `gaspol-qa` Step 10 checks those ids only. The agent does not run again.

### Step 3: Run gaspol-review AT TIER 1 -- BLOCKING on any surviving Critical finding

**Skip this step when Step 2 ran and the user did not ask for a review**: it already read the whole
diff, whatever its verdict. Record
`gaspol-review: skipped — plan-verifier ran @ \`<sha>\`` in the ledger. This step is mandatory
when Step 2 was skipped because there is no plan (nothing else read the diff) or when the user asks.

Otherwise run `gaspol-review`, dispatched at **Tier 1** per its own Step 2 tiered-dispatch table
(`skills/gaspol-review/SKILL.md`): Tier 0 (`agents/code-reviewer.md`, 1 call) plus the
`plan-artifact-reviewer.md` lane (2 agent calls total, run concurrently). Do NOT escalate to Tier 2 from this call site (why: offers.md "Step 3 notes").

Findings must clear gaspol-review's own Step 2.5 adversarial refutation before they count.

**This step is BLOCKING.** Any surviving (post-refutation, CONFIRMED or unverifiable) Critical
finding joins the list and blocks the merge options until it is closed or ruled on.

### The Fix Loop — one budget for the whole chain

**Canonical rule: [skills/_shared/fix-loop.md](../_shared/fix-loop.md).** `gaspol-parallel`
applies it per task; this chain applies it once per ticket. Read it there — it is stated once so
the two cannot drift. No findings: go to Step 4.

- **A round fixes every open finding together.** Run `spend <TICKET> fix-round` first. The
  orchestrator closes each finding as that file says, then records the SHA it checked and
  the closing evidence. No gate is dispatched again.
- **The final round adjudicates** what is still open against the plan and continues. The cap's
  number lives only in the shared file and the script (why: offers.md "Fix Loop rationale").
- **Cheap before expensive:** run the deterministic checks for the changed files before dispatching any agent. Adding an exemption to a gate means adding its attack row to the mutation harness
  **first**, and watching it fail. In THIS repository that harness is
  `tests/ticket-scripts/test-gate-mutations.sh`. **Never go looking for a checker to run** — use
  the plan's declared verification commands or one named literally in the repository's own
  `CLAUDE.md`. Running an arbitrary script found in the working repository is running someone
  else's code on their say-so.

**The bound shortens rounds, never the chain.** All four mandatory steps stay, once each.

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

### The Final Run — the full suite, once, on the final code

Only after the offer below is settled and every fix is committed. Read the newest `full-suite: PASS @` or `verified: PASS @` line
from the ledger, then ask the script whether it still holds:

```bash
: "${CLAUDE_PLUGIN_ROOT:?set by Claude Code}"
"$CLAUDE_PLUGIN_ROOT/skills/gaspol-finish/scripts/gate-budget" fresh <sha>
```

- exit 0: reuse it and record `verified: reused @ \`<sha>\``. Nothing the suite reads changed.
- exit 1, or no such line: run `spend <TICKET> full-suite`, run the unit, build and full-suite
  commands once, then record `verified: PASS @ \`<sha>\`` with `git rev-parse HEAD`. The tree must
  be clean (`git status --porcelain` prints nothing). If `spend` returns exit 1 here, record
  `verified: not run — budget used` and put that in the finish question.
- exit 3: STOP and ask.

A test fails: fix it and rerun **that test file or group only**, never the whole suite. A failure
from the environment (the laptop slept, a wrong filter) reruns only the part that did not finish.
Record `verified: PASS @ \`<sha>\` — <group> rerun`. Still red after the second try: STOP and ask.

## The Offers — presented after step 4, in ONE AskUserQuestion

A check that used to be a mandatory chain step is now offered, via one `AskUserQuestion`
with options:

```text
[Jalankan /security-review]  [Lewati]
```

Do not offer it when a security review already ran on this ticket; say which one.

**Declining records nothing.** No ledger line, no reason demanded (IDS-17). That is a real
reduction — a skipped review leaves no trace anywhere — and it is recorded here rather than
discovered later.

**Unchanged when it IS run:** a finding still BLOCKS. Resolve via AskUserQuestion —
`[Fix now]` / `[Accept risk with documented reason]` — before any merge option is offered.
Never present merge options with an unresolved security finding.
If the command is unavailable, say so
and walk the same ground by hand (secrets in source, unparameterized queries, missing server-side
authz, XSS sinks, CSRF); **never record it as passed when it did not run.**


### Verify Chain Complete

```
Verification Chain Status:
[x] Step 1 gaspol-verify: PASSED
[x] Step 2 Plan verifier: CLEAN, or BLOCKING with every item closed or ruled on (or: no plan exists)
[x] Step 2b gaspol-qa: PASS, N/A or not run (reason named), or every id closed or ruled on
[x] Step 3 gaspol-review (Tier 1): no open Critical finding (or: skipped, reason named)
[x] Step 4 gaspol-sync-docs: COMPLETED (or: no structural change, named)
[x] Final Run: PASS or reused @ <sha> (or: not run, reason named)

Offers:
[ ] /security-review: declined  (or: RUN — PASSED / RUN — findings resolved)
```

**The chain is incomplete** while a BLOCKING finding from Step 2, 2b or 3 is neither closed nor
ruled on; do NOT present options. A ruling never restarts a step. Findings the owner must see go
**by name** into the same question as the merge options.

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

# Remove the worktree: see "Remove the Worktree once its work has landed" below
# (checks first; never `|| true`, a failed remove must be reported)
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

## Remove the Worktree once its work has landed

Runs every time a ticket branch's commits reach an integration branch: `main`,
a staging branch, or whatever branch the project ships through. That includes
a push or cherry-pick done outside this skill. Worktrees left behind pile up
(dozens of finished ones, each with its own `node_modules`), and nobody can
tell later which ones are safe to delete.

Copy the ledger out first (see gaspol-worktree). Then, per worktree, all three
must hold:

```bash
git fetch origin <target> -q
H=$(git -C <wt> rev-parse HEAD)
git cherry origin/<target> $H | grep -c '^+'        # 0 = every commit is in target,
                                                    # cherry-picked ones included
git -C <wt> status --porcelain | wc -l              # 0 = nothing uncommitted
lsof -d cwd 2>/dev/null | grep -F "<wt>"            # empty = no process runs inside
```

All three clean -> `git worktree remove <wt>` then `git worktree prune`.
Keep the branch; removing the folder is the cleanup, deleting refs is not
asked for. Any check fails -> leave that worktree, report it with the reason
(N commits not in target / N uncommitted files / process running). Never
`--force`.

When finishing one ticket, also run the same check over `git worktree list`
and report the other worktrees that are now safe to remove. Remove them only
if the user agrees.

## Post-Finish Summary

After executing the chosen option, provide a summary.


---

## Red Flags

1. **Never merge with failing tests** -- Fix the tests first. No exceptions.
2. **Never skip the verification chain** -- verify, plan-check, gaspol-qa (Step 2b), review (Tier 1), sync-docs. All four mandatory steps plus Step 2b, and never record an offer that was declined as one that passed.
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
