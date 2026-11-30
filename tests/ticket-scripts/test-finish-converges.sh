#!/usr/bin/env bash
# IDS-27: the end-of-ticket chain must converge. These pin the rules that stop one fix from
# reopening every gate, and refuse the sentences that caused the loop.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.." || exit 1
F=0
# Whitespace-normalised: markdown prose wraps, and a line-scoped grep misses a wrapped phrase.
flat() { tr '\n' ' ' < "$1" | tr -s ' '; }
has() { case "$(flat "$1")" in *"$2"*) echo "PASS: $1: $2" ;; *) echo "FAIL: $1 lacks: $2"; F=$((F+1)) ;; esac; }
no()  { case "$(flat "$1")" in *"$2"*) echo "FAIL: $1 still says: $2"; F=$((F+1)) ;; *) echo "PASS: $1 dropped: $2" ;; esac; }
LOOP=skills/_shared/fix-loop.md; FIN=skills/gaspol-finish/SKILL.md; QA=skills/gaspol-qa/SKILL.md
VER=skills/gaspol-verify/SKILL.md; SQ=skills/_shared/senior-qa.md; PV=agents/plan-verifier.md
VL=skills/_shared/verification-loop.md

has $LOOP "Two rounds maximum"
has $LOOP "one budget for the whole ticket"
has $LOOP "A gate that has run is closed"
has $LOOP "A re-check never opens a new finding"
has $LOOP "Pre-existing defects never block"
has $LOOP "When the owner says stop"
has $LOOP "gate-budget"
no  $LOOP "Five rounds"

for g in plan-verifier senior-qa review fix-round full-suite; do has $FIN "spend <TICKET> $g"; done
has $FIN '"$CLAUDE_PLUGIN_ROOT/skills/gaspol-finish/scripts/gate-budget"'
has $FIN "Collect, then fix once"
has $FIN "The Final Run"
no  $FIN "re-run from Step 2"
no  $FIN "The round cap applies per gate"
no  $FIN "Fix commits change HEAD"

has $QA "Never dispatch the agent again"
has $QA "PRE-EXISTING"
no  $QA "The domain pre-run still runs whole"
no  $QA "domain pre-run still runs whole"
no  $QA "run the steps again with this scope"
has $SQ "PRE-EXISTING"

has $PV "never block"
no  $PV "unapproved PARTIAL > 0"
no  $VER "Re-run the FULL verification"
has $VER "gate-budget\" fresh"
has $VL "full-suite: PASS @"
has $VL "do not run the same command again on the same code"
no skills/gaspol-parallel/SKILL.md "round-5"
no skills/gaspol-parallel/references/process-flow.md "five rounds"

# gaspol-parallel hands the end-of-ticket gates to finish instead of running them a first time.
for f in skills/gaspol-parallel/SKILL.md skills/gaspol-parallel/references/process-flow.md; do
  no $f "Run \`plan-verifier\` agent (BLOCKING"
  has $f "Run no end-of-ticket gate here"
done

# Positive controls: both helpers can fail.
( F=0; has $LOOP "zz-not-present" >/dev/null; [ $F -eq 1 ] ) || { echo "FAIL: has() cannot fail"; F=$((F+1)); }
( F=0; no $LOOP "Fix Loop" >/dev/null; [ $F -eq 1 ] ) || { echo "FAIL: no() cannot fail"; F=$((F+1)); }
if [ $F -eq 0 ]; then echo "test-finish-converges: ALL PASS"; else echo "$F failed"; exit 1; fi
