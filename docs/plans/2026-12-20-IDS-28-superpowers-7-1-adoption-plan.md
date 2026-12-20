# IDS-28: adopt superpowers v7.1.0 into gaspol-dev — Implementation Plan

> **For Claude:** REQUIRED SKILL: Use gaspol-execute to implement this plan.
> **CRITICAL:** This plan specifies real integrations. During execution,
> NEVER substitute placeholders for real data sources without explicit
> user approval. If a data source doesn't exist yet, STOP and ask.
> **Progress ledger — HARD PER-PHASE GATE:** `.gaspol/progress/PROGRESS-<TICKET>.md` (TICKET = this plan's ticket, from the header below; created by `gaspol-plan` at plan-write time — see Plan Document Header step 7). After EACH phase and **BEFORE** starting the next, STOP and do BOTH: (a) tick that phase's `## Checklist` line, (b) append a `## Log` line ending with the handoff cursor. This is **blocking**, like a test gate: no next phase until both are written. **Never batch all updates at the end** — a crash mid-run must leave a truthful state, not a stale one. Update ONLY this file — never the shared `.gaspol/progress.md` (that keeps concurrent plans from clobbering each other). **Backward compatibility:** older ledgers at `.gaspol/progress/<slug>.md` or the shared `.gaspol/progress.md` are STILL READ when a plan's header names them — only NEW plans write the `PROGRESS-<TICKET>.md` path.
> **Self-contained:** this plan is the COMPLETE spec. It must be executable by an agent with **no other context** — a fresh post-`/compact` session, or an external executor in a separate process that cannot see this chat or read a linked PDF. Every file path, contract, config key, and convention it needs is written here **verbatim**, not merely referenced. If it lives only in the conversation, copy it in.

**Ticket:** IDS-28
**Ledger:** .gaspol/progress/PROGRESS-IDS-28.md
**Format:** waves-v1

**Verification commands:**
- detect-stack: no stack markers for this project — verification is plan-declared only

## Goal

Adopt the parts of obra/superpowers v7.1.0 (released 2026-12-11, local copy at
`/Users/alisadikin/Drive-D/claude-plugin/superpowers`, MIT) that close real gaps in gaspol-dev.
gaspol-dev already took superpowers up to v7.0.2 (see `CHANGELOG.md` "Not adopted" under 1.33.x).
Each adopted item stops a concrete failure superpowers measured or that this repo still has:
commits landing on `main`, gitignored brainstorm sessions erased with a worktree, a worktree
missing the plan just committed, deferred findings lost after the session, reviewers seeing
only commit subject lines, implementers missing the plan's goal, the last phase's brief carrying
plan-level sections, a `feat:` prefix copied into repos that do not use it, and a duplicate per-task review that
costs tokens.

Decided by Ali on 2026-12-20: items 1–7 plus "one reviewer per task" are in. NOT in: the
hook-heredoc rewrite (risk only, never observed on Ali's machine) and superpowers'
`receiving-code-review` (see Out of scope).

## Architecture Context

- Skills live in `skills/gaspol-*/SKILL.md`; long detail lives in `skills/<skill>/references/*.md`.
  `skills/gaspol-parallel/references/process-flow.md` repeats Steps 5–7 of
  `skills/gaspol-parallel/SKILL.md` — any change to those steps is made in BOTH files.
- Tests are bash scripts in `tests/ticket-scripts/`, one file per concern, run directly
  (`bash tests/ticket-scripts/<name>.sh`), exit non-zero on any FAIL. House style for prose
  assertions (copy this helper block verbatim into each new test file):
  ```bash
  #!/usr/bin/env bash
  set -uo pipefail
  cd "$(dirname "${BASH_SOURCE[0]}")/../.." || exit 1
  F=0
  flat() { tr '\n' ' ' < "$1" | tr -s ' '; }
  has() { case "$(flat "$1")" in *"$2"*) echo "PASS: $1: $2" ;; *) echo "FAIL: $1 lacks: $2"; F=$((F+1)) ;; esac; }
  no()  { case "$(flat "$1")" in *"$2"*) echo "FAIL: $1 still says: $2"; F=$((F+1)) ;; *) echo "PASS: $1 dropped: $2" ;; esac; }
  # ... assertions ...
  [ "$F" -eq 0 ] && echo "ALL PASS" || { echo "$F FAIL"; exit 1; }
  ```
- `tests/description-audit.sh` fails a skill `description:` that narrates mechanism (markers
  such as "Dispatches", "two-stage review"). A description holds trigger conditions only.
- `tests/ticket-scripts/test-model-gate.sh` names `code-quality-reviewer-prompt.md` (line 8) —
  Phase G must keep it green.
- Scripts are POSIX/BSD-safe bash + awk (macOS). No GNU-only flags (`sed -i` without suffix,
  `grep -P`, awk `match()` arrays).
- Repo root `CLAUDE.md` holds a file table per script/test; new tests get a row (Phase H).
- **Size budget (pre-existing, measured 2026-12-20):** `tests/ticket-scripts/test-skill-trim-<skill>.sh`
  holds each trimmed SKILL.md under 18,000 bytes; `test-skill-size.sh` holds every SKILL.md under
  20,000. `gaspol-execute/SKILL.md` is 17,991 bytes (9 left); `gaspol-finish/SKILL.md` is 18,715
  (already over); `gaspol-parallel/SKILL.md` 17,906. New detail therefore goes into that skill's
  `references/` file; the body keeps one pointer line and the gate's condition and consequence, and
  is trimmed so it ends under 18,000. `test-skill-references.sh` requires every new reference file
  to be pointed at from its SKILL.md.
- **Baseline (2026-12-20):** 70 of 80 `tests/ticket-scripts` pass. The 10 red ones are pre-existing
  on `main`: CLAUDE.md footer says 1.36.0 while plugin.json says 1.36.3 (`test-ids8-docs`,
  `test-naming-convention`, `test-plan-verifier-spec`, `test-prior-art-gate`, `test-skill-delegation`),
  `test-release-1-36-0` (pins 1.36.0), finish over budget (`test-finish-senior-qa`,
  `test-skill-trim-finish`), and QA prose (`test-gaspol-qa`, `test-senior-qa`). A phase is green when it
  turns no passing test red.

## Tech Stack

Markdown skills, bash, POSIX awk, git. No package manager, no build.

## Data Integration Map

| Feature | Data Source | Hook/API | Exists? | Action |
|---------|-----------|----------|---------|--------|
| Branch guard | current branch | `git branch --show-current` | Yes | Use existing |
| Worktree has local commits | source HEAD recorded before create | `git merge-base --is-ancestor` | Yes | Use existing |
| Ignored-file check at cleanup | worktree files under `.gaspol/` | `git status --porcelain --ignored` | Yes | Use existing |
| Deferred findings in PR | ledger `## Utang terbuka` + `Task <N>: minor (deferred):` lines | ledger file `.gaspol/progress/PROGRESS-<TICKET>.md` | Yes | Use existing |
| Plan goal in task brief | plan `## Goal` section | `skills/gaspol-parallel/scripts/task-brief` awk | No | Create (awk block, same fence rule) |
| Full commit messages for reviewer | git history | `git log --format` in `skills/gaspol-parallel/scripts/review-package` | Yes | Change format |

## Out of scope

- Superpowers `receiving-code-review`: gaspol had the same skill as `gaspol-receive-review` and
  deleted it on 2026-11-29 after zero invocations since v1.0 (guarded by
  `tests/ticket-scripts/test-receive-review-removed.sh`). Ali confirmed on 2026-12-20: do not re-add.
- Superpowers "closing checks before final review": already covered — `agents/plan-verifier.md`
  line 30 extracts EVERY actionable bullet of the plan, not only phases, and `gaspol-finish`
  Step 2 runs it BLOCKING.
- Plan template "paths, not line numbers": `skills/gaspol-plan/references/phase-template.md`
  already names files by path only. Only the `feat:` prefix is changed (Phase D).
- Hook heredoc rewrite, brainstorm question reduction (rejected in 1.33), Windows/Pi/OpenCode/
  Cursor fixes, `diagnosing-superpowers`, visual-companion keyboard fixes.

---

### Phase A: Branch guard in gaspol-execute and gaspol-auto

**Deps:** none
**Complexity:** light — two prose edits in two skill files, no design decision.
**Estimated time:** 10 minutes

**Files:**
- Modify: `skills/gaspol-execute/references/pre-execution.md` (full guard text, as Step 0b)
- Modify: `skills/gaspol-execute/SKILL.md` (section `## Pre-Execution Protocol`: one `**Step 0b:**` bullet pointing at the reference; trim the same number of bytes elsewhere in the body so it stays under 18,000)
- Modify: `skills/gaspol-auto/SKILL.md` (section `### Pre-Flight Gate (MANDATORY)`, add item after **2. Clean git state**)
- Test: `tests/ticket-scripts/test-ids28-branch-guard.sh`

**Steps:**
1. Write failing test for the branch guard text in both skills. Expected error: `FAIL: skills/gaspol-execute/SKILL.md lacks: Never commit a plan's work to main or master`
2. Run `bash tests/ticket-scripts/test-ids28-branch-guard.sh`, confirm it fails for that reason
3. Add to `pre-execution.md` (as Step 0b) and to `gaspol-auto/SKILL.md`, wording identical: **"Branch guard (BLOCKING):** run `git branch --show-current`. Output `main` or `master` → create and switch to a ticket branch (`git switch -c <ticket-lowercase>-<kebab-topic>`) or a worktree via `gaspol-worktree` before Phase A. Never commit a plan's work to main or master unless the user said so when handing over the plan; that permission is written in the ledger under `## Keputusan saat jalan`. Empty output (detached HEAD) → STOP and ask with AskUserQuestion. The branch name already exists → STOP and ask: switch to it or pick a new name."
4. In `gaspol-execute/SKILL.md` add `- **Step 0b:** branch guard — never on main/master; see references/pre-execution.md.` and cut equal bytes from wordy body prose without removing any gate. Test asserts in `pre-execution.md` AND `gaspol-auto/SKILL.md`: `Never commit a plan's work to main or master`, `detached HEAD`, `## Keputusan saat jalan`, `already exists`; asserts `Step 0b` in execute SKILL.md; asserts `wc -c < skills/gaspol-execute/SKILL.md` is under 18000
5. Run the test, `test-skill-trim-execute.sh`, `test-execute-trim.sh`, `test-skill-size.sh`, `test-skill-references.sh`; confirm all pass
6. Commit: "gaspol-execute, gaspol-auto: branch guard before Phase A (IDS-28)"

**Verification:**
- [ ] `pre-execution.md` and `gaspol-auto` carry the same guard sentence, including the detached-HEAD and existing-branch stops
- [ ] `gaspol-execute/SKILL.md` stays under 18,000 bytes and its trim tests pass
- [ ] The exception (user said "commit to main") is recorded in the ledger, not just in chat
- [ ] Error paths: detached HEAD and existing branch name each have an explicit STOP
- [ ] Edge cases: `master` named alongside `main`; observability: the ledger line records who allowed main

---

### Phase B: gaspol-worktree — local commits, zsh `path`, ignore check on the chosen dir, multi-repo

**Deps:** none
**Complexity:** medium — one skill file with four edits, pattern already in the repo.
**Estimated time:** 15 minutes

**Files:**
- Modify: `skills/gaspol-worktree/SKILL.md` (Step 1a, Step 1b, `## Quick Reference`)
- Test: `tests/ticket-scripts/test-ids28-worktree.sh`

**Steps:**
1. Write failing test for the four worktree rules. Expected error: `FAIL: skills/gaspol-worktree/SKILL.md lacks: merge-base --is-ancestor "$SRC_HEAD" HEAD`
2. Run the test, confirm it fails for that reason
3. Before Step 1a, add: record `SRC_HEAD=$(git rev-parse HEAD)` before creating the worktree. After creating it (1a or 1b), run `git -C "$wt_path" merge-base --is-ancestor "$SRC_HEAD" HEAD`. Exit 0 → continue. Exit 1 → the new worktree started from another base (often the remote default branch) and lacks local commits such as the plan just committed: STOP, show `git log --oneline HEAD..$SRC_HEAD` (from the source checkout), and ask with AskUserQuestion: `[Rebase worktree ke HEAD lokal]` / `[Pakai base worktree apa adanya]`. Any other exit → STOP and report.
4. In Step 1b, rename the shell variable `path` to `wt_path` everywhere (in zsh, `path` is tied to `PATH`; assigning it breaks `git` lookup). Add one sentence saying why.
5. In Step 1b safety verification, replace the two-directory `git check-ignore` line with a check on the chosen directory only: `git check-ignore -q "$LOCATION"` — the old OR passed for `worktrees/` when only `.worktrees/` was ignored.
6. Add a Quick Reference row: `| Plan spans several repos | One worktree per repo, same branch name in each |`
7. Test asserts: `merge-base --is-ancestor "$SRC_HEAD" HEAD`, `wt_path`, `git check-ignore -q "$LOCATION"`, `One worktree per repo`; and `no` for `path="$LOCATION` and for `|| git check-ignore -q worktrees`
8. Run the test, confirm ALL PASS
9. Commit: "gaspol-worktree: verify local commits, zsh-safe variable, exact ignore check (IDS-28)"

**Verification:**
- [ ] A worktree missing `SRC_HEAD` triggers a STOP with both choices, never a silent continue
- [ ] No `path=` assignment remains in the skill's shell examples
- [ ] The ignore check names only the directory actually chosen
- [ ] Error path: an exit other than 0/1 from merge-base is reported, not treated as pass

---

### Phase C: gaspol-finish — gitignored session files block worktree removal

**Deps:** none
**Complexity:** medium — moves one section into a new reference and edits the moved checks; pattern already in the repo (references/).
**Estimated time:** 10 minutes

**Files:**
- Create: `skills/gaspol-finish/references/worktree-cleanup.md` (the moved section, plus the fourth check)
- Modify: `skills/gaspol-finish/SKILL.md` (section `## Remove the Worktree once its work has landed`: keep the gate's condition and consequence in two or three sentences, move the bash block and detail to the reference, add the pointer line)
- Test: `tests/ticket-scripts/test-ids28-finish-cleanup.sh`

**Steps:**
1. Write failing test for the ignored-file check. Expected error: `FAIL: skills/gaspol-finish/references/worktree-cleanup.md lacks: status --porcelain --ignored`
2. Run the test, confirm it fails for that reason
3. Move the section's bash block and detail into `references/worktree-cleanup.md`; in SKILL.md keep: every check clean → remove; any check fails → keep the worktree and ask; plus `Read references/worktree-cleanup.md before removing a worktree.` Then add a fourth check to the moved bash block: `git -C <wt> status --porcelain --ignored -- .gaspol/brainstorm .gaspol/tasks | grep '^!!'   # empty = no unsaved session files`. Add one sentence: `git status --porcelain` does not show gitignored files, so a brainstorm session or task briefs would be erased silently. (The ledger is already copied out per `gaspol-worktree` "Copy the ledger out BEFORE `git worktree remove`".)
4. Change "All three clean" to "All four clean". Add: any check fails → list the files at risk and ask with AskUserQuestion (`[Salin ke main tree lalu hapus worktree]` / `[Biarkan worktree]`). No answer → the worktree stays.
5. Test asserts in the reference: `status --porcelain --ignored`, `.gaspol/brainstorm`, `All four clean`, `No answer`; `no` for `All three clean`; asserts SKILL.md names `references/worktree-cleanup.md` and is under 18000 bytes
6. Run the test, `test-skill-trim-finish.sh`, `test-finish-senior-qa.sh`, `test-skill-references.sh`, `test-finish-gates.sh`; confirm the first passes, the two size-red baseline tests now pass, and nothing that passed turned red
7. Commit: "gaspol-finish: keep worktrees holding gitignored session files (IDS-28)"

**Verification:**
- [ ] The cleanup block has four checks and the gate sentence says four
- [ ] `gaspol-finish/SKILL.md` is under 18,000 bytes; `test-skill-trim-finish.sh` and `test-finish-senior-qa.sh` turn green
- [ ] A worktree holding `.gaspol/brainstorm/` files is never removed without an explicit answer
- [ ] Edge case: no `.gaspol/` dir at all → grep prints nothing → counts as clean (sentence says so)
- [ ] Observability: the files at risk are listed by path in the question

---

### Phase D: Deferred findings go into the PR body; drop the `feat:` prefix

**Deps:** C
**Complexity:** light — prose and template edits in three files, no design decision.
**Estimated time:** 10 minutes

**Files:**
- Modify: `skills/gaspol-finish/SKILL.md` (section `### Option 2: Push and Create PR`: one pointer sentence only; the body must stay under 18,000 bytes)
- Modify: `skills/gaspol-finish/references/offers.md` (section `## Option 2: Push and Create PR (detail)`)
- Modify: `skills/gaspol-plan/references/phase-template.md` (step 5 of the example)
- Test: `tests/ticket-scripts/test-ids28-pr-body.sh`

**Steps:**
1. Write failing test for the deferred-findings PR section. Expected error: `FAIL: skills/gaspol-finish/references/offers.md lacks: ## Deferred`
2. Run the test, confirm it fails for that reason
3. In `offers.md` `## Option 2: Push and Create PR (detail)`, add: the PR body ends with a `## Deferred` section copied from the ledger's `## Utang terbuka` and every `Task <N>: minor (deferred):` line. Nothing deferred → write `None.` under the heading, so a reader knows it was checked. Git history alone cannot recover these.
4. In `offers.md`, change `gh pr create --title "feat: description" --body "## Summary\n..."` to `gh pr create --title "<description in the repo's own commit style>" --body-file <file>` and show the body file with `## Summary` and `## Deferred`.
5. In `phase-template.md`, change `5. Commit: "feat: add SegmentCard with workspace integration"` to `5. Commit: "Add SegmentCard with workspace integration" (follow the repo's own commit style)`.
6. In SKILL.md `### Option 2`, add one sentence: `The PR body carries a ## Deferred section; see references/offers.md.` Test asserts: `## Deferred`, `Utang terbuka` and `--body-file` in offers.md; `## Deferred` in SKILL.md; SKILL.md under 18000 bytes; `no` for `"feat: ` in offers.md and phase-template.md
7. Run the test, confirm ALL PASS; also run `bash tests/ticket-scripts/test-finish-offer.sh` and confirm it still passes
8. Commit: "gaspol-finish: deferred findings in the PR body; no forced feat: prefix (IDS-28)"

**Verification:**
- [ ] The PR body rule names both sources (ledger debt section and per-task minor lines)
- [ ] The empty case writes `None.` rather than dropping the heading
- [ ] No `feat:` example remains in finish or plan templates
- [ ] `test-finish-offer.sh` still passes

---

### Phase E: task-brief carries the plan Goal and stops at plan-level sections

**Deps:** none
**Complexity:** medium — awk change in one script plus its existing test, pattern already in the script.
**Estimated time:** 15 minutes

**Files:**
- Modify: `skills/gaspol-parallel/scripts/task-brief`
- Modify: `tests/ticket-scripts/test-task-brief.sh`

**Steps:**
1. Write failing test for the brief carrying `## Goal` and the last phase stopping at `## Execution Waves`. Expected error: `FAIL: brief lacks plan goal`
2. Run `bash tests/ticket-scripts/test-task-brief.sh`, confirm it fails for that reason (fixture plan: two phases, a `## Goal` paragraph before them, a `## Execution Waves` section after the last phase with no `---` between)
3. In the phase-extraction awk (the `RAW=` program), end the block also on `line ~ /^## /` (both the fenced `hid_end` test and the unfenced end test). Today the block ends only on `^### ` or `---`, so the last phase swallows `## Execution Waves` and anything after it.
4. Add a `GOAL_BLOCK` awk, same `$FENCE_FN` prefix and CR strip as `HEADER_BLOCK`: start at a line equal to `## Goal`, print until the next `^## ` heading, skip fenced lines' heading detection. Emit it in the brief before `---` as `## Plan goal (from the plan)`. Plan without `## Goal` → nothing emitted, brief unchanged.
5. Test cases: (a) goal present → brief contains the goal text; (b) last phase → brief lacks `Execution Waves`; (c) plan without `## Goal` → brief identical to before; (d) a `## Goal` string inside a code fence is NOT picked up
6. Run the test, confirm ALL PASS (existing cases included)
7. Commit: "task-brief: carry the plan goal; stop the last phase at plan-level headings (IDS-28)"

**Verification:**
- [ ] Every brief for a plan with `## Goal` shows the goal paragraph verbatim
- [ ] The last phase's brief ends before `## Execution Waves`
- [ ] Edge cases: no Goal section; Goal inside a fence; CRLF plan file — each has a test case
- [ ] Existing `test-task-brief.sh` cases still pass (fence status codes unchanged)

---

### Phase F: review-package gives reviewers full commit messages

**Deps:** none
**Complexity:** light — one line in one script plus a test, no design decision.
**Estimated time:** 10 minutes

**Files:**
- Modify: `skills/gaspol-parallel/scripts/review-package` (the `## commits` block)
- Test: `tests/ticket-scripts/test-ids28-review-package.sh`

**Steps:**
1. Write failing test for a commit body appearing in the package. Expected error: `FAIL: package lacks commit body`
2. Run the test, confirm it fails: the test makes a scratch repo with `mktemp -d`, commits twice (second commit message has a subject and a body line `Why: keeps X`), runs `review-package <first> HEAD` there, greps the output file for `Why: keeps X`
3. Replace `git log --oneline "$BASE..$HEAD"` with `git log --format='%h %s%n%n%b%n---' "$BASE..$HEAD"`
4. Test also asserts: BASE=`HEAD~1` still refused with exit 3; a tree id as BASE exits 2 with `bad BASE`
5. Run the test, confirm ALL PASS; run `skills/gaspol-parallel/scripts/review-package --self-test` and confirm `self-test PASS`
6. Commit: "review-package: include full commit messages (IDS-28)"

**Verification:**
- [ ] The package shows each commit's body, not only the subject
- [ ] `--self-test` still passes
- [ ] Error paths: HEAD~1 refusal (exit 3) and non-commit BASE (exit 2) unchanged and tested
- [ ] The scratch repo is removed at test end (`trap 'rm -rf "$T"' EXIT`)

---

### Phase G: gaspol-parallel — one reviewer per task

**Deps:** E, F
**Complexity:** complex — changes the review interface used by every parallel task across five files.
**Estimated time:** 15 minutes

**Files:**
- Create: `skills/gaspol-parallel/task-reviewer-prompt.md`
- Delete: `skills/gaspol-parallel/spec-reviewer-prompt.md`, `skills/gaspol-parallel/code-quality-reviewer-prompt.md` (only after `grep -rn` shows no other reference outside this phase's files)
- Modify: `skills/gaspol-parallel/SKILL.md` (line 22 process summary; `#### Step 5`, `#### Step 6`; `### Spec Review Keeps Failing`, `### Quality Review Finds Architectural Issues`)
- Modify: `skills/gaspol-parallel/references/process-flow.md` (same Steps 5–6)
- Modify: `tests/ticket-scripts/test-model-gate.sh` and whatever script it checks, if they name the deleted prompt
- Test: `tests/ticket-scripts/test-ids28-one-reviewer.sh`

**Steps:**
1. Write failing test for a single task review step. Expected error: `FAIL: skills/gaspol-parallel/SKILL.md lacks: #### Step 5: Task Review`
2. Run the test, confirm it fails for that reason
3. Create `task-reviewer-prompt.md` by merging the two prompts: spec compliance first (reads ACTUAL CODE, not the implementer's report; placeholder data is CRITICAL), then code quality. One verdict list with severities Critical / Important / Minor. Keep every check both old prompts had — merge, do not drop.
4. Replace Steps 5 and 6 in BOTH SKILL.md and process-flow.md with one `#### Step 5: Task Review`: dispatch `subagent_type: "gaspol-dev:code-reviewer"`, `model: "opus"`, with `task-reviewer-prompt.md` and the review-package path. Keep the adversarial refutation paragraph, the Fix Loop, and the Minor-deferred ledger rule unchanged. Renumber `Step 7: Mark Complete` to `Step 6`. Add one sentence: the whole branch still gets its final review in `gaspol-finish`; a second per-task pass found nothing the first did not and cost tokens.
5. Update line 22 summary to `Implementer → Task Review`. Merge the two failure subsections into `### Task Review Keeps Failing`.
6. Update `test-model-gate.sh` (and the gate it tests) to name `task-reviewer-prompt.md`
7. Test asserts: `#### Step 5: Task Review` and `task-reviewer-prompt.md` in both SKILL.md and process-flow.md; `no` for `Step 6: Code Quality Review` and `spec-reviewer-prompt.md` in both; the prompt file contains `placeholder` and `ACTUAL CODE`
8. Run the new test, `bash tests/ticket-scripts/test-model-gate.sh`, `bash tests/ticket-scripts/test-skill-trim-parallel.sh`, `bash tests/description-audit.sh`; confirm all pass
9. Commit: "gaspol-parallel: one reviewer per task, full branch review stays at finish (IDS-28)"

**Verification:**
- [ ] Exactly one review dispatch per task in both SKILL.md and process-flow.md
- [ ] The merged prompt keeps every check of both old prompts (diff the bullet lists, none lost)
- [ ] Refutation, Fix Loop and Minor-deferred rules are unchanged
- [ ] No file in the repo still references a deleted prompt (`grep -rn` empty)
- [ ] `test-model-gate.sh`, `test-skill-trim-parallel.sh`, `description-audit.sh` pass

---

### Phase H: Release — CHANGELOG, version, CLAUDE.md rows

**Deps:** A, B, C, D, E, F, G
**Complexity:** light — metadata edits, no design decision.
**Estimated time:** 10 minutes

**Files:**
- Modify: `CHANGELOG.md`, `.claude-plugin/plugin.json` (and every manifest `tests/ticket-scripts/marketplace-manifest` checks), `CLAUDE.md` (file-table rows for the new tests and `task-reviewer-prompt.md`)
- Test: `tests/ticket-scripts/test-ids28-release.sh`

**Steps:**
1. Write failing test for the release entry. Expected error: `FAIL: CHANGELOG.md lacks: [1.37.0]`
2. Run the test, confirm it fails for that reason
3. Add `## [1.37.0] - <date>` to CHANGELOG.md: one bullet per adopted item (A–G), a `### Not adopted` list copied from this plan's Out of scope, and the source `obra/superpowers v7.1.0 (MIT)`
4. Bump version to 1.37.0 in every manifest; run `tests/ticket-scripts/marketplace-manifest` and confirm it passes
5. Add CLAUDE.md rows for each new test file, `task-reviewer-prompt.md` and `references/worktree-cleanup.md`; remove rows for the two deleted prompts. Set CLAUDE.md's footer version to 1.37.0 so it matches plugin.json (the baseline's five version-mismatch failures)
6. Run the full `tests/ticket-scripts` suite once, each file with its shebang interpreter, in sequence. Expected: only `test-release-1-36-0` (pins the old release) and the two QA-prose tests stay red; record them in the ledger's `## Utang terbuka`
7. Commit: "release 1.37.0: superpowers v7.1.0 adoption (IDS-28)"

**Verification:**
- [ ] CHANGELOG lists each adopted item and the not-adopted list
- [ ] All manifests agree on 1.37.0
- [ ] CLAUDE.md names no deleted file
- [ ] All IDS-28 tests pass in one sequential run
- [ ] The five version-mismatch baseline failures are green; the remaining red tests are listed in `## Utang terbuka`

---

## Execution Waves

```text
wave 1 lane 1: A
wave 1 lane 2: B
wave 1 lane 3: C
wave 1 lane 4: E
wave 1 lane 5: F
wave 2 lane 1: D
wave 2 lane 2: G
wave 3 lane 1: H
phase A complexity=light model=sonnet effort=low review=none
phase B complexity=medium model=sonnet effort=medium review=none
phase C complexity=medium model=sonnet effort=medium review=none
phase D complexity=light model=sonnet effort=low review=none
phase E complexity=medium model=sonnet effort=medium review=none
phase F complexity=light model=sonnet effort=low review=none
phase G complexity=complex model=sonnet effort=high review=opus
phase H complexity=light model=sonnet effort=low review=none
```
