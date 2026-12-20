#!/usr/bin/env bash
# test-gaspol-qa.sh — the gaspol-qa skill carries the Step 2b orchestration (IDS-25 Phase J)
#
# Markdown IS the executed surface: SKILL.md is the instruction list the main session follows, so
# a flipped word ("never merges" -> "merges") changes behaviour and no compiler notices. Every
# rule is pinned by its OWN exact sentence, case-sensitive, against a whitespace-normalised copy.
# The ORDER of the ten steps is pinned by the line numbers of their headings and of the lines that
# carry the load-bearing commands.
#
# The second half mutates temp copies and requires each mutation to make the pins FAIL. A pin that
# survives its own mutation does not bite. It also plants a RELATIVE domain-lint call in a temp copy
# of the repo and requires test-kb-no-hardcoded-path.sh to catch it.
#
# GASPOL_QA_SKILL overrides the skill path; the mutation pass uses it.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
SKILL="${GASPOL_QA_SKILL:-$REPO_ROOT/skills/gaspol-qa/SKILL.md}"
HOOK="$REPO_ROOT/hooks/session-start.sh"
USING="$REPO_ROOT/skills/using-gaspol/SKILL.md"
PROMPT="$REPO_ROOT/tests/skill-triggering/prompts/gaspol-qa.txt"
RUNALL="$REPO_ROOT/tests/skill-triggering/run-all.sh"

fail() { echo "FAIL: $*" >&2; exit 1; }
note() { echo "  ok — $*"; }

[ -f "$SKILL" ] || fail "skills/gaspol-qa/SKILL.md missing"

NORM="$(mktemp)"
trap 'rm -f "$NORM"' EXIT
tr '\n' ' ' < "$SKILL" | tr -s ' \t' ' ' > "$NORM"
has() { grep -qF -- "$1" "$NORM" || fail "skills/gaspol-qa/SKILL.md does not carry: $1"; }

echo "test-gaspol-qa: frontmatter..."
[ "$(head -n1 "$SKILL")" = "---" ] || fail "does not open with a frontmatter fence"
CLOSE="$(awk 'NR>1 && /^---$/ {print NR; exit}' "$SKILL")"
[ -n "$CLOSE" ] || fail "frontmatter fence is never closed"
FM="$(sed -n "2,$((CLOSE - 1))p" "$SKILL")"
printf '%s\n' "$FM" | grep -qxF 'name: gaspol-qa' || fail "frontmatter lacks 'name: gaspol-qa'"
printf '%s\n' "$FM" | grep -q '^description: "Use when .\+"$' || fail "description is missing or does not start with 'Use when'"
printf '%s\n' "$FM" | grep -qvE '^(name|description):' && fail "frontmatter carries a line that is not name/description"
note "name gaspol-qa, description starts 'Use when'"

echo "test-gaspol-qa: references..."
for ref in 'skills/_shared/senior-qa.md' 'skills/_shared/domain-specs.md' \
           'skills/_shared/domain-spec-writer-prompt.md' 'skills/_shared/domain-file.md' \
           'skills/_shared/live-app-check.md' 'skills/_shared/fix-loop.md'; do
    has "$ref"
    [ -f "$REPO_ROOT/$ref" ] || fail "the skill points at $ref and it does not exist"
done
note "the committed interfaces are pointed at, and exist"

echo "test-gaspol-qa: step headings, in order..."
heading_line() { grep -n "^### Step $1: " "$SKILL" | head -n1 | cut -d: -f1; }
prev=0
for n in 1 2 3 4 5 6 7 8 9 10; do
    l="$(heading_line "$n")"
    [ -n "$l" ] || fail "no '### Step $n: ' heading"
    [ "$l" -gt "$prev" ] || fail "Step $n is not after Step $((n - 1))"
    prev="$l"
done
note "ten step headings, ascending"

echo "test-gaspol-qa: the load-bearing lines sit in the right step..."
first_line() { grep -nF -- "$1" "$SKILL" | head -n1 | cut -d: -f1; }
L_LINT="$(first_line 'skills/gaspol-verify/scripts/domain-lint" docs/qa/DOMAIN.md')"
L_PRERUN="$(first_line 'npx playwright test --grep @RULE-')"
L_DISPATCH="$(first_line 'subagent_type: "gaspol-dev:senior-qa"')"
L_REFUTE="$(first_line 'subagent_type: "general-purpose"')"
L_WRITER="$(first_line 'skills/_shared/domain-spec-writer-prompt.md')"
L_FINAL="$(first_line 'senior-qa: PASS @ <sha>')"
for v in L_LINT L_PRERUN L_DISPATCH L_REFUTE L_WRITER L_FINAL; do
    [ -n "${!v}" ] || fail "could not locate the line for $v in the skill"
done
[ "$L_LINT" -lt "$L_PRERUN" ]    || fail "domain-lint must come before the domain pre-run"
[ "$L_PRERUN" -lt "$L_DISPATCH" ] || fail "the domain pre-run must come before the Senior QA dispatch"
[ "$L_DISPATCH" -lt "$L_REFUTE" ] || fail "the Senior QA dispatch must come before the refuters"
[ "$L_REFUTE" -lt "$L_WRITER" ]  || fail "the refuters must come before the writer"
S1="$(heading_line 1)"; S2="$(heading_line 2)"; S3="$(heading_line 3)"; S4="$(heading_line 4)"
S5="$(heading_line 5)"; S6="$(heading_line 6)"; S7="$(heading_line 7)"; S8="$(heading_line 8)"
S9="$(heading_line 9)"; S10="$(heading_line 10)"
[ "$L_LINT" -gt "$S1" ] && [ "$L_LINT" -lt "$S2" ]       || fail "domain-lint is not inside Step 1"
[ "$L_PRERUN" -gt "$S4" ] && [ "$L_PRERUN" -lt "$S5" ]   || fail "the pre-run is not inside Step 4"
[ "$L_DISPATCH" -gt "$S5" ] && [ "$L_DISPATCH" -lt "$S6" ] || fail "the dispatch is not inside Step 5"
[ "$L_REFUTE" -gt "$S6" ] && [ "$L_REFUTE" -lt "$S7" ]   || fail "the refuter dispatch is not inside Step 6"
[ "$L_WRITER" -gt "$S7" ] && [ "$L_WRITER" -lt "$S8" ]   || fail "the writer is not inside Step 7"
[ "$L_FINAL" -gt "$S9" ] && [ "$L_FINAL" -lt "$S10" ]    || fail "the final ledger lines are not in Step 9"
note "domain-lint < pre-run < dispatch < refuters < writer < final line, each in its own step"

echo "test-gaspol-qa: Step 1 — anchored domain-lint and detect-app-target..."
has ': "${CLAUDE_PLUGIN_ROOT:?CLAUDE_PLUGIN_ROOT is unset}"'
has '"$CLAUDE_PLUGIN_ROOT/skills/gaspol-verify/scripts/domain-lint" docs/qa/DOMAIN.md'
has 'It sits on its own line because inside `$(...)` an unset variable would read as a lint failure'
# the guard must not sit inside the command substitution
if grep -nE '[$][(]"[$][{]CLAUDE_PLUGIN_ROOT:[?]' "$SKILL" >/dev/null; then
    fail "the CLAUDE_PLUGIN_ROOT guard sits inside a command substitution"
fi
has 'skills/gaspol-execute/scripts/detect-app-target'
if grep -nE '^[[:space:]]*[A-Za-z_][A-Za-z_0-9]*="[$][(]"?skills/gaspol-verify/scripts/domain-lint' "$SKILL" >/dev/null; then
    fail "the skill calls domain-lint by a relative path"
fi
note "domain-lint is called through CLAUDE_PLUGIN_ROOT, never relatively"

echo "test-gaspol-qa: Step 2, 3 — the early exits..."
has 'No user-visible or business behaviour changed in `BASE..HEAD`'
has 'senior-qa: N/A — <reason>'
has 'senior-qa: not run — no app surface'
has 'senior-qa: not run — DOMAIN.md absent, creation declined: <reason>'
has 'The reason is mandatory and an empty one is refused.'
has 'exit 4'
has 'skills/_shared/domain-file.md'
has 'exit 1 is BLOCKING: fix DOMAIN.md'
has 'exit 3 is UNKNOWN: STOP and ask'
has 'senior-qa: not run — DOMAIN.md not approved'
note "N/A, no-app-surface, creation declined with a reason, lint exits 1 and 3, draft"

echo "test-gaspol-qa: Step 4 — one shared window and the pre-run..."
has 'Launch Chrome ONCE, as a small window in a corner of the screen, with `--remote-debugging-port=9222`.'
has 'PW_CDP_ENDPOINT'
has 'PLAYWRIGHT_MCP_CDP_ENDPOINT'
has '--cdp-endpoint'
has 'Never open a second window silently.'
has 'Never close the window.'
has '[Show the setup command and stop]'
has '[Allow a second window for this run]'
has '[Skip domain tests — record `domain-specs: not run — no shared browser`]'
has 'ask ONE `AskUserQuestion`'
has 'domain-prerun: not applicable — no domain specs'
has 'Hold the red pre-run result until after the refuters; do not write a ledger line for it yet'
has 'maestro test .maestro/domain/'
has 'The web command runs only when `tests/e2e/domain/` holds at least one `*.spec.ts` file.'
has 'The Maestro command runs only when `.maestro/domain/` holds at least one `*.yaml` file.'
has 'Check the MCP config first, without navigating: run `claude mcp get playwright`'
has 'Never navigate before the config check shows the MCP attached.'
has 'This attach check has not been run against a live Playwright MCP; treat a failed check as not attached.'
# v1.36.2: Claude in Chrome is the fallback shared window; the ask-once rule moved to "Neither is available" (IDS-29)
has 'Not attached, or `claude mcp get` fails: fall back to Claude in Chrome when its tools'
has 'record `browser: claude-in-chrome — Playwright MCP not attached`'
has 'Neither is available: before any `browser_navigate`, ask ONE `AskUserQuestion`'
has 'print the MCP setup with `--cdp-endpoint http://127.0.0.1:9222`, record `senior-qa: not run — Playwright MCP not attached to the shared browser` and stop.'
has 'run no pre-run and no writer, and do not dispatch the agent on the web lane; record `senior-qa: not run — no shared browser`.'
has 'neither the macOS path, `google-chrome` nor `chromium` exists: record `senior-qa: not run — no Chrome found` and stop.'
has 'Run the domain pre-run BEFORE the Senior QA dispatch.'
note "window launched once, never second silently, three-way modal, pre-run before dispatch"

echo "test-gaspol-qa: Step 5 — the dispatch..."
has 'Dispatch `gaspol-dev:senior-qa` with `model: "opus"` (`model-tier: judge`)'
has 'exactly the inputs section 1 of `skills/_shared/senior-qa.md` lists'
has '.gaspol/qa/<TICKET>/'
note "senior-qa dispatched on Opus, tier written beside it, inputs by pointer"

echo "test-gaspol-qa: Step 6 — refutation is done here..."
has 'Write ONE final line:'
has 'Pre-run red and a finding survived: `senior-qa: BLOCKING @ <sha> — regression RULE-3; RULE-12, UX-checkout-1`.'
has 'The regression ids come before the `;` and the surviving finding ids after it.'
has 'Pre-run red only: `senior-qa: BLOCKING @ <sha> — regression <ids>`.'
has 'A finding survived, pre-run not red: `senior-qa: BLOCKING @ <sha> — <ids>`'
has 'Refutation is done here, by this skill: a subagent cannot dispatch subagents.'
has 'dispatch one refuter per finding marked `needs refutation`'
dup="$(grep -o 'marked `needs refutation`' "$NORM" | wc -l | tr -d ' ')"
[ "$dup" = "1" ] || fail "the phrase 'marked needs refutation' appears $dup times, expected once"
has 'with `model: "opus"` and write `model-tier: judge` beside it'
has 'Default to REFUTED; an unverifiable finding is kept.'
has 'The agent'"'"'s verdict line is provisional.'
has 'Write the final `senior-qa:` line only after every refuter has ruled.'
has 'Refuters run one at a time, because they share the one browser window.'
note "refuter per BUSINESS and UX-4 finding on Opus, default REFUTED, final line only after them"

echo "test-gaspol-qa: Step 7 — PASS, the writer, coverage..."
has 'domain-spec-writer-prompt.md'
has 'Commit only the files the writer reports.'
has 'Use `git add` by exact path, never `git add .`'
has 'domain-specs: written — <n> file(s) @ <sha>'
has 'domain-specs: not written — <reason>'
has '`rule-coverage:`'
has 'domain-lint" --coverage docs/qa/DOMAIN.md'
has 'rule-coverage: n/a — no domain test dirs'
has 'Build the list from the directories that exist; a missing directory makes the lint exit 3.'
note "writer only on PASS, only its files committed, coverage line recorded"

echo "test-gaspol-qa: Step 8 — owner modals..."
has 'one `AskUserQuestion` for each `RULE-NEW-<n>` approval and one for each `CONFLICT` ruling'
has 'UX severity 3 is appended to `## Utang terbuka` with its screenshot path'
has 'UX severity 0 to 2 is listed in the report only.'
has 'An approved rule blocks from the next ticket on, never retroactively.'
note "RULE-NEW and CONFLICT each get their own modal; UX 3 recorded, UX 0-2 report only"

echo "test-gaspol-qa: Step 9, 10 — the ledger, standalone, re-run..."
has 'senior-qa: PASS @ <sha>'
has 'senior-qa: BLOCKING @ <sha> — <ids>'
has 'No ledger (no ticket): print the result and record nothing.'
has 'This skill never merges, never pushes and never closes the browser.'
has 'Never dispatch the agent again, and never a new refuter.'
has 'The failed ids are every id on both sides of the `;` in the BLOCKING line.'
has 'The `<ids>` list mixes `RULE-<n>`, `FLOW-<n>` and `UX-<screen>-<n>`; never assume every id is a RULE.'
has 'skills/_shared/fix-loop.md'
note "ledger lines, no-ledger records nothing, never merges, mixed-id re-run scope"

echo "test-gaspol-qa: size..."
BYTES="$(wc -c < "$SKILL" | tr -d ' ')"
[ "$BYTES" -le 18000 ] || fail "SKILL.md is $BYTES bytes, the ceiling is 18,000"
note "$BYTES bytes"

echo "test-gaspol-qa: the model-gate vocabulary..."
if grep -qiE 'haiku' "$SKILL"; then fail "the deleted third model tier is named in the skill"; fi
note "no deleted tier named"

echo "test-gaspol-qa: registrations..."
grep -qF 'gaspol-qa' "$HOOK"  || fail "hooks/session-start.sh does not name gaspol-qa"
grep -qF 'QA business flow / UX review' "$HOOK" || fail "hooks/session-start.sh lacks the routing line"
grep -qF '`gaspol-qa`' "$USING" || fail "skills/using-gaspol/SKILL.md does not name gaspol-qa in its table"
[ -s "$PROMPT" ] || fail "tests/skill-triggering/prompts/gaspol-qa.txt is missing or empty"
grep -qF '"gaspol-qa"' "$RUNALL" || fail "tests/skill-triggering/run-all.sh does not list gaspol-qa"
note "session-start.sh, using-gaspol, the trigger prompt and run-all.sh"

echo "test-gaspol-qa: the kb gate covers domain-lint..."
grep -qF 'gaspol-verify/scripts/(spec-pointer|blast-radius-diff|ledger-gate|model-gate|domain-lint)' \
    "$REPO_ROOT/tests/ticket-scripts/test-kb-no-hardcoded-path.sh" \
    || fail "test-kb-no-hardcoded-path.sh does not list domain-lint in ANCHORED_SCRIPTS"
grep -qF 'gaspol-verify/scripts/domain-lint' "$REPO_ROOT/tests/ticket-scripts/test-kb-no-hardcoded-path.sh" \
    || fail "test-kb-no-hardcoded-path.sh has no per-script control for domain-lint"
note "ANCHORED_SCRIPTS and the per-script control name domain-lint"

echo "test-gaspol-qa: the helper's own positive control..."
grep -qF -- 'definitely-not-in-this-file-xyzzy' "$NORM" \
    && fail "the phrase matcher matched a string that is not in the file — every assertion is vacuous"
echo "  ok — the matcher can fail"
grep -qF -- 'name: gaspol-qa' "$NORM" || fail "the phrase matcher cannot succeed on a string that is in the file"
echo "  ok — the matcher can succeed"

# ---------------------------------------------------------------------------------------------
# Mutation pass. Skipped when this script is itself the child of a mutation run.
# ---------------------------------------------------------------------------------------------
if [ -z "${GASPOL_QA_NO_MUTATE:-}" ]; then
    echo "test-gaspol-qa: mutation pass — every mutation must make the pins above FAIL..."
    MDIR="$(mktemp -d)"
    trap 'rm -f "$NORM"; rm -rf "$MDIR"' EXIT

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
        if GASPOL_QA_NO_MUTATE=1 GASPOL_QA_SKILL="$MDIR/SKILL.md" bash "${BASH_SOURCE[0]}" >/dev/null 2>&1; then
            fail "mutation SURVIVED (the pins do not bite): $name"
        fi
        echo "  ok — killed: $name"
    }

    # swap_steps <name> <step-a> <step-b> — exchange two whole step sections to break the order.
    swap_lines() {
        local name="$1" a="$2" b="$3"
        cp "$SKILL" "$MDIR/SKILL.md"
        python3 - "$MDIR/SKILL.md" "$a" "$b" <<'PYSWAP' || fail "swap '$name': a marker is not in the file"
import re, sys
path, a, b = sys.argv[1], sys.argv[2], sys.argv[3]
t = open(path, encoding="utf-8").read()
ia = t.find(a); ib = t.find(b)
if ia < 0 or ib < 0:
    sys.exit(1)
# swap the two marker strings: it moves each load-bearing line into the other's place
t = t.replace(a, "\0A\0", 1).replace(b, a, 1).replace("\0A\0", b, 1)
open(path, "w", encoding="utf-8").write(t)
PYSWAP
        if GASPOL_QA_NO_MUTATE=1 GASPOL_QA_SKILL="$MDIR/SKILL.md" bash "${BASH_SOURCE[0]}" >/dev/null 2>&1; then
            fail "order mutation SURVIVED (the order pins do not bite): $name"
        fi
        echo "  ok — killed: $name"
    }

    # step order
    swap_lines 'pre-run and dispatch swapped'  'npx playwright test --grep @RULE-' 'subagent_type: "gaspol-dev:senior-qa"'
    swap_lines 'dispatch and refuters swapped' 'subagent_type: "gaspol-dev:senior-qa"' 'subagent_type: "general-purpose"'
    swap_lines 'lint and pre-run swapped'      'skills/gaspol-verify/scripts/domain-lint" docs/qa/DOMAIN.md' 'npx playwright test --grep @RULE-'
    swap_lines 'refuters and writer swapped'   'subagent_type: "general-purpose"' 'skills/_shared/domain-spec-writer-prompt.md'
    # anchored domain-lint
    mutate 'domain-lint called relatively' \
        '"$CLAUDE_PLUGIN_ROOT/skills/gaspol-verify/scripts/domain-lint" docs/qa/DOMAIN.md' \
        'skills/gaspol-verify/scripts/domain-lint docs/qa/DOMAIN.md'
    mutate 'plugin-root guard moved inside the substitution' \
        ': "${CLAUDE_PLUGIN_ROOT:?CLAUDE_PLUGIN_ROOT is unset}"
rc=0
LINT="$("$CLAUDE_PLUGIN_ROOT/' \
        'rc=0
LINT="$("${CLAUDE_PLUGIN_ROOT:?CLAUDE_PLUGIN_ROOT is unset}/'
    # never merges
    mutate 'skill may merge'                   'This skill never merges, never pushes and never closes the browser.' 'This skill merges when the QA passes.'
    # refuter model
    mutate 'refuter model dropped'             'with `model: "opus"` and write `model-tier: judge` beside it' 'with the default model'
    mutate 'senior-qa model dropped'           'Dispatch `gaspol-dev:senior-qa` with `model: "opus"` (`model-tier: judge`)' 'Dispatch `gaspol-dev:senior-qa` with `model: "sonnet"`'
    mutate 'refuter default flipped'           'Default to REFUTED; an unverifiable finding is kept.' 'Default to CONFIRMED.'
    mutate 'refutation moved back to the agent' 'Refutation is done here, by this skill: a subagent cannot dispatch subagents.' 'The agent refutes its own findings.'
    # second window
    mutate 'second window allowed silently'    'Never open a second window silently.' 'Open a second window when the first is busy.'
    mutate 'window may be closed'              'Never close the window.' 'Close the window when the run ends.'
    mutate 'three-way modal loses its skip'    '[Skip domain tests — record `domain-specs: not run — no shared browser`]' '[Continue]'
    mutate 'window launched per test'          'Launch Chrome ONCE, as a small window in a corner of the screen, with `--remote-debugging-port=9222`.' 'Launch Chrome for each test.'
    # final line only after refuters
    mutate 'final line before the refuters'    'Write the final `senior-qa:` line only after every refuter has ruled.' 'Write the final `senior-qa:` line from the agent.'
    mutate 'verdict final without refuters'    "The agent's verdict line is provisional." "The agent's verdict line is final."
    mutate 'refuters run concurrently'         'Refuters run one at a time, because they share the one browser window.' 'Refuters run concurrently.'
    # no ledger records nothing
    mutate 'no ledger still records'           'No ledger (no ticket): print the result and record nothing.' 'No ledger (no ticket): create one.'
    # other gates
    mutate 'pre-run after dispatch'            'Run the domain pre-run BEFORE the Senior QA dispatch.' 'Run the domain pre-run after the Senior QA dispatch.'
    mutate 'writer commits everything'         'Commit only the files the writer reports.' 'Commit everything.'
    mutate 'N/A loses its reason'              'senior-qa: N/A — <reason>' 'senior-qa: N/A'
    mutate 'creation declined loses reason'    'creation declined: <reason>' 'creation declined'
    mutate 'empty reason allowed'              'The reason is mandatory and an empty one is refused.' 'The reason is optional.'
    mutate 'lint exit 1 not blocking'          'exit 1 is BLOCKING: fix DOMAIN.md' 'exit 1 is a warning'
    mutate 'lint exit 3 guessed'               'exit 3 is UNKNOWN: STOP and ask' 'exit 3 is treated as OK'
    mutate 're-run scope assumes RULE ids'     'never assume every id is a RULE.' 'every id is a RULE.'
    mutate 'agent dispatched again after a fix' 'Never dispatch the agent again, and never a new refuter.' 'Dispatch the agent again.'
    mutate 'UX 3 not recorded'                 'UX severity 3 is appended to `## Utang terbuka` with its screenshot path' 'UX severity 3 is ignored'
    mutate 'rule-new approved retroactively'   'An approved rule blocks from the next ticket on, never retroactively.' 'An approved rule blocks this ticket too.'
    mutate 'git add . allowed'                 'never `git add .`' 'or `git add .`'
    mutate 'cdp-endpoint value dropped'        'print the MCP setup with `--cdp-endpoint http://127.0.0.1:9222`' 'print the MCP setup'
    mutate 'skip option dispatches anyway'     'do not dispatch the agent on the web lane; record `senior-qa: not run — no shared browser`.' 'dispatch the agent anyway.'
    mutate 'attach probe navigates first'      'Never navigate before the config check shows the MCP attached.' 'Navigate first to see whether it is attached.'
    mutate 'config check dropped'              'Check the MCP config first, without navigating: run `claude mcp get playwright`' 'Navigate the MCP and look at the tabs'
    mutate 'untested attach check unflagged'   'treat a failed check as not attached.' 'a failed check is a pass.'
    mutate 'setup-and-stop records nothing'    'record `senior-qa: not run — Playwright MCP not attached to the shared browser` and stop.' 'and stop.'
    mutate 'red pre-run written before refuters' 'Hold the red pre-run result until after the refuters; do not write a ledger line for it yet' 'Write the regression line at once'
    mutate 'combined line form dropped'        'The regression ids come before the `;` and the surviving finding ids after it.' 'The ids follow.'
    mutate 'combined line example dropped'     'Pre-run red and a finding survived: `senior-qa: BLOCKING @ <sha> — regression RULE-3; RULE-12, UX-checkout-1`.' 'Pre-run red and a finding survived: the finding wins.'
    mutate 're-run ignores both sides'         'The failed ids are every id on both sides of the `;` in the BLOCKING line.' 'The failed ids are the regression ids.'
    mutate 'mobile pre-run dropped'            'maestro test .maestro/domain/' 'true'
    mutate 'coverage lists missing dirs'       'Build the list from the directories that exist; a missing directory makes the lint exit 3.' 'Pass both directories.'
    mutate 'no Chrome is not recorded'         'record `senior-qa: not run — no Chrome found` and stop.' 'continue.'
    mutate 'regression ledger line dropped'    'senior-qa: BLOCKING @ <sha> — regression <ids>' 'senior-qa: regression'
    mutate 'inputs no longer by pointer'       'exactly the inputs section 1 of `skills/_shared/senior-qa.md` lists' 'whatever seems useful'

    # A RELATIVE domain-lint call planted in a temp copy of the repo must trip the kb gate.
    echo "test-gaspol-qa: a relative domain-lint call must trip test-kb-no-hardcoded-path.sh..."
    PLANT="$(mktemp -d)"
    trap 'rm -f "$NORM"; rm -rf "$MDIR" "$PLANT"' EXIT
    mkdir -p "$PLANT/tests/ticket-scripts"
    cp -R "$REPO_ROOT/skills" "$REPO_ROOT/agents" "$REPO_ROOT/docs" "$PLANT/"
    cp "$REPO_ROOT/README.md" "$REPO_ROOT/CLAUDE.md" "$PLANT/"
    cp "$REPO_ROOT/tests/ticket-scripts/test-kb-no-hardcoded-path.sh" "$PLANT/tests/ticket-scripts/"
    if ! bash "$PLANT/tests/ticket-scripts/test-kb-no-hardcoded-path.sh" >/dev/null 2>&1; then
        fail "the kb gate is red on an unmodified temp copy, so the plant below would prove nothing"
    fi
    echo "  ok — the gate is green on the unmodified copy"
    printf '\nLINT="$(skills/gaspol-verify/scripts/domain-lint docs/qa/DOMAIN.md)"\n' >> "$PLANT/skills/gaspol-qa/SKILL.md"
    if bash "$PLANT/tests/ticket-scripts/test-kb-no-hardcoded-path.sh" >/dev/null 2>&1; then
        fail "a relative domain-lint call planted in skills/gaspol-qa/SKILL.md was NOT caught by test-kb-no-hardcoded-path.sh"
    fi
    echo "  ok — killed: relative domain-lint planted in the skill"
    cp "$REPO_ROOT/skills/gaspol-qa/SKILL.md" "$PLANT/skills/gaspol-qa/SKILL.md"
    printf '\nskills/gaspol-verify/scripts/domain-lint docs/qa/DOMAIN.md\n' >> "$PLANT/skills/gaspol-qa/SKILL.md"
    if bash "$PLANT/tests/ticket-scripts/test-kb-no-hardcoded-path.sh" >/dev/null 2>&1; then
        fail "a BARE relative domain-lint call planted in skills/gaspol-qa/SKILL.md was NOT caught by test-kb-no-hardcoded-path.sh"
    fi
    echo "  ok — killed: bare relative domain-lint planted in the skill"
    note "all mutations killed"
fi

echo "test-gaspol-qa: PASS"
