#!/usr/bin/env bash
# test-finish-senior-qa.sh — gaspol-finish carries Step 2b, the gate that invokes gaspol-qa (IDS-25 Phase F)
#
# Markdown IS the executed surface: a flipped word in Step 2b changes whether a failed QA still
# reaches the merge options, and no compiler notices. Every rule is pinned by its OWN exact
# sentence, case-sensitive, against a whitespace-normalised copy of the Step 2b section only (the
# existing Step 2 also says "Do NOT proceed to Step 3", so a whole-file match would prove nothing).
#
# The second half mutates temp copies of the skill and requires each mutation to make the pins
# FAIL. A pin that survives its own mutation does not bite.
#
# GASPOL_FINISH_SKILL overrides the skill path; the mutation pass uses it.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
SKILL="${GASPOL_FINISH_SKILL:-$REPO_ROOT/skills/gaspol-finish/SKILL.md}"

fail() { echo "FAIL: $*" >&2; exit 1; }
note() { echo "  ok — $*"; }

[ -f "$SKILL" ] || fail "skills/gaspol-finish/SKILL.md missing"

echo "test-finish-senior-qa: Step 2b exists, between Step 2 and Step 3..."
l2="$(grep -n '^### Step 2: ' "$SKILL" | head -n1 | cut -d: -f1 || true)"
l2b="$(grep -n '^### Step 2b: ' "$SKILL" | head -n1 | cut -d: -f1 || true)"
l3="$(grep -n '^### Step 3: ' "$SKILL" | head -n1 | cut -d: -f1 || true)"
[ -n "$l2" ] || fail "gaspol-finish has no '### Step 2: ' heading"
[ -n "$l3" ] || fail "gaspol-finish has no '### Step 3: ' heading"
[ -n "$l2b" ] || fail "gaspol-finish has no Step 2b"
[ "$l2b" -gt "$l2" ] || fail "Step 2b is not after Step 2"
[ "$l2b" -lt "$l3" ] || fail "Step 2b is not before Step 3"
note "Step 2 line $l2 < Step 2b line $l2b < Step 3 line $l3"

# Whitespace-normalised copy of the Step 2b section alone (to the next '### ' heading).
SEC="$(mktemp)"
trap 'rm -f "$SEC"' EXIT
awk -v s="$l2b" 'NR==s {print; next} NR>s && /^### / {exit} NR>s {print}' "$SKILL" \
    | tr '\n' ' ' | tr -s ' \t' ' ' > "$SEC"
has() { grep -qF -- "$1" "$SEC" || fail "Step 2b does not carry: $1"; }

echo "test-finish-senior-qa: the invocation and the three line forms..."
has 'Invoke `gaspol-qa`'
has 'its final `senior-qa:` ledger line'
has '`senior-qa: PASS @ <sha>`'
has '`senior-qa: N/A — <reason>`'
has '`senior-qa: not run — <reason>`'
has '`senior-qa: BLOCKING @ <sha> — <ids>`'
note "gaspol-qa invoked, final line read, every line form named"

echo "test-finish-senior-qa: the PASS reuse condition (IDS-21)..."
has 'Reuse a recorded PASS only when its `<sha>` equals `git rev-parse HEAD` and `git status --porcelain` prints nothing'
has 'otherwise run `gaspol-qa` again'
note "PASS reused only at this HEAD on a clean tree"

echo "test-finish-senior-qa: not-run is never a pass..."
has 'A not-run is recorded, never counted as passed.'

# Step 2's CLEAN branch must hand off to Step 2b, not jump to Step 3: an agent following the
# chain literally would otherwise skip the Senior QA gate (orchestrator finding, IDS-25 Phase F).
grep -qF -- '0 placeholders → proceed to Step 2b' "$SKILL" \
    || fail "Step 2's CLEAN branch does not hand off to Step 2b"
grep -qF -- '[x] Step 2b gaspol-qa: PASS (or N/A / not run, reason named)' "$SKILL" \
    || fail "the Verify Chain Complete status block has no Step 2b row"
# The whole bullet, as one sentence: a bare 'continue to Step 3' also matches the PASS bullet, so
# flipping this bullet to "stop and ask" would otherwise pass (review round 1, item 4).
has '`senior-qa: N/A — <reason>` or `senior-qa: not run — <reason>` — continue to Step 3. A not-run is recorded, never counted as passed.'
note "N/A and not run continue, a not-run is not counted as passed"

echo "test-finish-senior-qa: Step 2b is mandatory and reachable from every side (review round 1)..."
# Whole-file pins over a whitespace-normalised copy of the skill and of the offers reference.
ALL="$(mktemp)"; REF="$(mktemp)"
trap 'rm -f "$SEC" "$ALL" "$REF"' EXIT
tr '\n' ' ' < "$SKILL" | tr -s ' \t' ' ' > "$ALL"
tr '\n' ' ' < "$REPO_ROOT/skills/gaspol-finish/references/offers.md" | tr -s ' \t' ' ' > "$REF"
hasf() { grep -qF -- "$1" "$ALL" || fail "gaspol-finish does not carry: $1"; }
hasr() { grep -qF -- "$1" "$REF" || fail "references/offers.md does not carry: $1"; }
hasf 'Step 2b (`gaspol-qa`) is also mandatory; it is numbered 2b so the four step numbers stay fixed.'
hasf 'skip this step with documented reason and go to Step 2b.'
hasf 'Step 2b does not run either.'
hasf '**If gaspol-qa (Step 2b) is BLOCKING**, the chain is incomplete — fix, then re-run from Step 2b.'
hasf 'gaspol-qa (Step 2b), review (Tier 1), sync-docs. All four mandatory steps plus Step 2b, and never'
note "mandatory sentence, no-plan hand-off, Step 2 BLOCKING stops 2b, chain-complete BLOCKING line, red flags list"

echo "test-finish-senior-qa: a Step 2b fix re-runs the cheap check and voids Step 2's skip..."
has 'First run `gaspol-verify` Layer 1 again (cheap before expensive).'
has "Fix commits change HEAD, so Step 2's CLEAN no longer counts for Step 3's skip."
note "Layer 1 first; Step 2's CLEAN no longer feeds Step 3's skip"

echo "test-finish-senior-qa: the moved prose is still reachable from the body..."
hasf 'what Steps 1 and 4 ensure,'
hasf 'why Step 4 is evidence-gated,'
hasf 'and the section "What Step 2 gives up".'
hasf '(why: offers.md "Fix Loop rationale")'
hasf '(why: offers.md "Step 3 notes")'
hasr '## What Step 2 gives up'
hasr '## Fix Loop rationale'
hasr '## Step 3 notes'
note "pointer topic list restored; every moved section exists in offers.md"

echo "test-finish-senior-qa: BLOCKING stops the chain..."
has '`— regression <ids>`'
has '`— regression <ids>; <ids>`'
has 'back to fixing via `skills/_shared/fix-loop.md`'
grep -qF -- 'do not proceed to Step 3' "$SEC" || fail "Step 2b does not say: do not proceed to Step 3"
has 'Re-run Step 2b after the fix.'
note "BLOCKING (all three forms) goes to fix-loop.md and never reaches Step 3"

echo "test-finish-senior-qa: the four mandatory step names are still all there..."
for step in "gaspol-verify" "plan-verifier" "gaspol-review" "gaspol-sync-docs"; do
    grep -qF -- "$step" "$SKILL" || fail "gaspol-finish no longer names '$step'"
done
note "the four mandatory steps intact; Step 2b is an addition, not a rename"

echo "test-finish-senior-qa: the body stays under the compaction cut..."
bytes="$(wc -c < "$SKILL" | tr -d ' ')"
[ "$bytes" -le 18000 ] || fail "SKILL.md is $bytes bytes, over the 18,000 budget"
note "$bytes bytes <= 18000"

# ---------------------------------------------------------------------------------------------
# Mutation pass. Skipped when this script is itself the child of a mutation run.
# ---------------------------------------------------------------------------------------------
if [ -z "${GASPOL_FINISH_NO_MUTATE:-}" ]; then
    echo "test-finish-senior-qa: mutation pass — every mutation must make the pins above FAIL..."
    MDIR="$(mktemp -d)"
    trap 'rm -f "$SEC" "$ALL" "$REF"; rm -rf "$MDIR"' EXIT

    # mutate <name> <from> <to> — one planted defect in a temp copy of the skill.
    mutate() {
        local name="$1" from="$2" to="$3"
        cp "$SKILL" "$MDIR/SKILL.md"
        python3 - "$MDIR/SKILL.md" "$from" "$to" <<'PYMUT' || fail "mutation '$name': the text to mutate is not in the file (the mutation table is stale)"
import re, sys
path, old, new = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(path, encoding="utf-8").read()
pat = re.compile(r"\s+".join(re.escape(w) for w in old.split(" ")))
if not pat.search(text):
    sys.exit(1)
open(path, "w", encoding="utf-8").write(pat.sub(lambda m: new, text, count=1))
PYMUT
        if GASPOL_FINISH_NO_MUTATE=1 GASPOL_FINISH_SKILL="$MDIR/SKILL.md" bash "${BASH_SOURCE[0]}" >/dev/null 2>&1; then
            fail "mutation SURVIVED (the pins do not bite): $name"
        fi
        echo "  ok — killed: $name"
    }

    # delete_section <name> — remove the whole Step 2b section (heading to the next '### ').
    delete_section() {
        local name="$1"
        awk '/^### Step 2b: / {skip=1; next} skip && /^### / {skip=0} !skip {print}' "$SKILL" > "$MDIR/SKILL.md"
        cmp -s "$SKILL" "$MDIR/SKILL.md" && fail "delete '$name': nothing was deleted (the section is not there)"
        if GASPOL_FINISH_NO_MUTATE=1 GASPOL_FINISH_SKILL="$MDIR/SKILL.md" bash "${BASH_SOURCE[0]}" >/dev/null 2>&1; then
            fail "mutation SURVIVED (the pins do not bite): $name"
        fi
        echo "  ok — killed: $name"
    }

    # position: Step 2b moved after Step 3 (heading text swapped)
    mutate 'Step 2b renamed Step 3b (position)'  '### Step 2b: ' '### Step 3b: '
    delete_section 'Step 2b section deleted entirely'
    # invocation
    mutate 'gaspol-qa invocation dropped'        'Invoke `gaspol-qa`' 'Consider the QA'
    mutate 'final line not read'                 'its final `senior-qa:` ledger line' 'any ledger line'
    # stop
    mutate 'BLOCKING no longer stops'            'do not proceed to Step 3' 'proceed to Step 3'
    mutate 'fix-loop pointer dropped'            'back to fixing via `skills/_shared/fix-loop.md`' 'back to fixing'
    mutate 'no re-run after the fix'             'Re-run Step 2b after the fix.' 'Move on.'
    # combined regression forms
    mutate 'combined regression form dropped'    '`— regression <ids>; <ids>`' '`— <ids>`'
    mutate 'regression form dropped'             '`— regression <ids>`' '`— <ids>`'
    # PASS reuse
    mutate 'PASS reused at any sha'              'only when its `<sha>` equals `git rev-parse HEAD` and `git status --porcelain` prints nothing' 'whenever it is in the ledger'
    mutate 'dirty tree allowed'                  'and `git status --porcelain` prints nothing' 'whatever the tree'
    mutate 'stale PASS not re-run'               'otherwise run `gaspol-qa` again' 'otherwise trust it'
    # not-run is never a pass
    mutate 'not-run counted as passed'           'A not-run is recorded, never counted as passed.' 'A not-run counts as passed.'
    mutate 'not-run blocks'                      '`senior-qa: not run — <reason>`' '`senior-qa: not run`'
    mutate 'N/A loses its reason'                '`senior-qa: N/A — <reason>`' '`senior-qa: N/A`'
    mutate 'Step 2 CLEAN skips Step 2b'          '0 placeholders → proceed to Step 2b' '0 placeholders → proceed to Step 3'
    mutate 'status block drops Step 2b'          '[x] Step 2b gaspol-qa: PASS (or N/A / not run, reason named)' ''
    # review round 1
    mutate 'not-run bullet flipped to stop'      '`senior-qa: not run — <reason>` — continue to Step 3.' '`senior-qa: not run — <reason>` — stop and ask.'
    mutate 'Step 2b no longer mandatory'         'Step 2b (`gaspol-qa`) is also mandatory; it is numbered 2b so the four step numbers stay fixed.' ''
    mutate 'no-plan skip goes to Step 3'         'skip this step with documented reason and go to Step 2b.' 'skip this step with documented reason.'
    mutate 'Step 2 BLOCKING lets 2b run'         'Step 2b does not run either.' ''
    mutate 'chain-complete BLOCKING line gone'   '**If gaspol-qa (Step 2b) is BLOCKING**, the chain is incomplete — fix, then re-run from Step 2b.' ''
    mutate 'red flags omit gaspol-qa'            'gaspol-qa (Step 2b), review (Tier 1), sync-docs. All four mandatory steps plus Step 2b, and never' 'review (Tier 1), sync-docs. All four mandatory steps, and never'
    mutate 'Layer 1 not re-run after a 2b fix'   'First run `gaspol-verify` Layer 1 again (cheap before expensive).' ''
    mutate 'Step 2 CLEAN still feeds Step 3 skip' "Fix commits change HEAD, so Step 2's CLEAN no longer counts for Step 3's skip." ''
    mutate 'pointer drops Steps 1 and 4'          'what Steps 1 and 4 ensure,' ''
    mutate 'pointer drops the evidence gate'     'why Step 4 is evidence-gated,' ''
    mutate 'moved section not named'             'and the section "What Step 2 gives up".' '.'
    mutate 'fix-loop rationale pointer dropped'  '(why: offers.md "Fix Loop rationale")' ''
    mutate 'step 3 notes pointer dropped'        '(why: offers.md "Step 3 notes")' ''
fi

echo "PASS: test-finish-senior-qa (Step 2b present and ordered, gaspol-qa invoked, BLOCKING stops, PASS reuse guarded, not-run never a pass)"
