# The Fix Loop — shared by `gaspol-parallel`, `gaspol-auto`, `gaspol-qa` and `gaspol-finish`

A review that reports findings needs a bounded way to close them. This file is the single source
for that bound. **The rule is stated once, here** — a second copy is a copy that will disagree
with the first.

**Why it was rewritten (IDS-27).** The old bound was five rounds *per gate*, and any commit
invalidated every gate that had passed. So a fix for one gate reopened the others, and each
re-check could report something new. One real ticket ran `plan-verifier` seven times and spent
over four hours in `gaspol-finish`. Each gate was bounded; the chain was not.

---

## The round

A fix round is **one fix of ALL open findings plus one check that they are closed**.
**Two rounds maximum.**

- **Per task or phase** (`gaspol-parallel`, `gaspol-auto`): two rounds for that task's review.
- **At the end of a ticket** (`gaspol-finish`, with `gaspol-qa` inside it): **one budget for the
  whole ticket**, shared by every gate, never one per gate. It is counted by
  `skills/gaspol-finish/scripts/gate-budget`, not from memory.

**Round 1 — resume the fixer that already has the context.** Send every open finding verbatim, in
one batch. If the harness cannot message a live subagent, dispatch a fresh one with the persistent
artifacts (the brief path and the report file in `gaspol-parallel`; the plan, the ledger and the
findings in `gaspol-finish`).

**Round 2 — only for findings that are still open.** Dispatch a fresh fixer **one model tier
above** the one that got stuck (see [docs/rubric-model-switching.md](../../docs/rubric-model-switching.md)),
framed as: *"a prior attempt worked this; you own it now — read the report for what was tried."*

**Every round:** the fixer fixes, runs the tests covering the amended code, and records
**the covering tests, the command run, and its output** — all three. Name the covering tests in
the fix message. A fix never triggers the full suite; that runs once, at the end.

## Closing a finding

- **Important finding:** the orchestrator closes it. Read the fix diff and the covering test that
  was red before the fix and green after it. Do not dispatch an agent for this.
- **Critical finding in a task or phase review:** dispatch one scoped re-review agent.
- **At the end of a ticket:** the orchestrator closes every finding the same way, Critical too. A
  UI finding is closed by repeating that finding's own steps once. No agent gate runs again.

A scoped re-review reads the **fix diff**, never the whole branch. `FIX_BASE` is **the head the
previous review saw**; the re-reviewer gets `FIX_BASE..HEAD` and nothing else.

- `gaspol-parallel`: `scripts/review-package <FIX_BASE> HEAD`, dispatched with
  [gaspol-parallel/re-review-prompt.md](../gaspol-parallel/re-review-prompt.md).

**Never pass `HEAD~1` as a base.** A multi-commit fix has more than one commit, and `HEAD~1`
silently drops all but the last.

## What may not restart the loop

- **A gate that has run is closed** for this ticket. A later commit does not reopen it, and its
  result stays the record for the SHA it read. The later commit is covered by its own test, the
  orchestrator's reading of the diff, and the final full suite.
- **A re-check never opens a new finding.** It answers one question: is this finding closed? The
  only exception is a Critical defect that the fix itself introduced; it joins the next round if
  one is left. Anything else goes to `## Utang terbuka`.
- **Pre-existing defects never block.** A defect that already exists at `BASE` is not this
  ticket's. Record it in `## Utang terbuka`. If it can lose data, give wrong money or stock
  numbers, or open a security hole, also tell the owner once, in the final question. Do not fix it
  in this ticket unless the owner asks.
- **New wishes are new scope.** A request the owner adds during the gates gets its own failing test
  and its own fix. It does not rerun the gates.

## Cheap gates before expensive ones

Before dispatching any agent in a fix round, run the deterministic checks for the files that
changed. A red tree makes a review worthless: it audits code that is about to change.

Where a repository keeps a **mutation harness** over its own gates (this one keeps
`tests/ticket-scripts/test-gate-mutations.sh`), it is part of that cheap pass when a gate changed.
Adding an exemption to a gate means adding its attack row to the harness **first**, and watching
it fail.

## Round 2 is the breaker, not a wall

When it trips, **adjudicate** each still-open finding yourself: weigh it against the governing
document — the plan, with the spec as binding authority — record the ruling, and continue.
**Stop and ask the user only when every path forward is a guess.** Never start a third round on
your own.

**One thing adjudication cannot waive.** An open finding from this ticket that can lose data, give
wrong money or stock numbers, open a security hole, or crash the main flow goes to the owner, by
name, in the final question. It is never merged silently. This is one question, not another round.

**A finding that conflicts with what the plan mandates is yours to rule on** before you act on
it. Do not dismiss the finding because the plan mandates it, and do not dispatch a fix that
contradicts the plan without a recorded ruling.

## When the owner says stop

"Finish it now", "stop checking", "hurry up", "percepat", "selesaikan saja", or any plain sign
that the checking takes too long, ends the loop **at once**:

1. Start no new agent gate, no new round and no new full suite. Stop the gates still running.
2. Record each gate that did not finish as `not run — owner stopped the checks`, never as passed.
3. Name every check that is known to be red, every open finding and every gate that did not run,
   in one short list, then do what the owner asked.

This is not permission to merge or push: it only ends the checking. A merge the owner did not ask
for still needs the finish question. If a test is known to be red, say so and ask once before
merging.

## What the bound gives up

A fix made after a gate ran is not read by that gate again. A defect the fix introduces is caught
by its covering test or the final full suite, or it is not caught. That is the accepted price of a
chain that ends.
