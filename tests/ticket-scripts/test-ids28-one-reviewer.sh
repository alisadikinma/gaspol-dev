#!/usr/bin/env bash
# test-ids28-one-reviewer.sh — gaspol-parallel runs ONE reviewer per task (IDS-28 Phase G).
# The old two-step review (spec, then quality) is merged into task-reviewer-prompt.md.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.." || exit 1
F=0
flat() { tr '\n' ' ' < "$1" | tr -s ' '; }
has() { case "$(flat "$1")" in *"$2"*) echo "PASS: $1: $2" ;; *) echo "FAIL: $1 lacks: $2"; F=$((F+1)) ;; esac; }
no()  { case "$(flat "$1")" in *"$2"*) echo "FAIL: $1 still says: $2"; F=$((F+1)) ;; *) echo "PASS: $1 dropped: $2" ;; esac; }

P=skills/gaspol-parallel
for f in "$P/SKILL.md" "$P/references/process-flow.md"; do
  has "$f" '#### Step 5: Task Review'
  has "$f" 'task-reviewer-prompt.md'
  has "$f" '#### Step 6: Mark Complete'
  has "$f" 'subagent_type: "gaspol-dev:code-reviewer"'
  has "$f" 'final review in `gaspol-finish`'
  has "$f" 'Adversarial refutation'
  has "$f" 'minor (deferred)'
  no  "$f" 'Step 6: Code Quality Review'
  no  "$f" 'Step 5: Spec Review'
  no  "$f" 'Step 7: Mark Complete'
  no  "$f" 'spec-reviewer-prompt.md'
  no  "$f" 'code-quality-reviewer-prompt.md'
done
has "$P/SKILL.md" 'Implementer → Task Review'
has "$P/SKILL.md" '### Task Review Keeps Failing'
no  "$P/SKILL.md" '### Spec Review Keeps Failing'
no  "$P/SKILL.md" '### Quality Review Finds Architectural Issues'

R="$P/task-reviewer-prompt.md"
if [ -f "$R" ]; then
  has "$R" 'placeholder'
  has "$R" 'ACTUAL CODE'
  has "$R" 'model: "opus"'
  has "$R" 'Critical'
  has "$R" 'Important'
  has "$R" 'Minor'
else
  echo "FAIL: $R missing"; F=$((F+1))
fi
for old in spec-reviewer-prompt.md code-quality-reviewer-prompt.md; do
  if [ -e "$P/$old" ]; then echo "FAIL: $P/$old still exists"; F=$((F+1)); else echo "PASS: $P/$old deleted"; fi
done

# Review round 1 (Opus, Important): no surface may describe a second per-task review stage.
no skills/gaspol-review/SKILL.md "quality review stage"
no skills/gaspol-review/SKILL.md "Reviewing before spec review passes"
no skills/gaspol-parallel/references/modes.md "template for quality review"
no skills/gaspol-parallel/references/task-tracking.md "Re-run spec review"
no skills/gaspol-parallel/implementer-prompt.md "cause the spec review to fail"
has skills/gaspol-parallel/SKILL.md "Skipping task review (or its spec pass)"

[ "$F" -eq 0 ] && echo "ALL PASS" || { echo "$F FAIL"; exit 1; }
