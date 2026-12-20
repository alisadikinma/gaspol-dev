#!/usr/bin/env bash
# agents/spec-reviewer.md was deleted 2026-12-20: since IDS-28 gaspol-parallel runs one task review
# (code-reviewer + task-reviewer-prompt.md), and no skill dispatched spec-reviewer any more.
# Every installed agent loads into every session, so an agent nothing calls is a standing cost.
# Guards: the file is gone, nothing live dispatches or lists it, and the agent counts match the folder.
# History (CLAUDE.md IDS-18 section, CHANGELOG, docs/plans) may still name it on purpose.
set -u
cd "$(dirname "$0")/../.." || exit 1
F=0
fail() { echo "FAIL: $1"; F=$((F+1)); }

[ -e agents/spec-reviewer.md ] && fail "agents/spec-reviewer.md still exists"

hits="$(grep -rln 'gaspol-dev:spec-reviewer' skills agents hooks rules README.md docs/*.md 2>/dev/null)"
[ -n "$hits" ] && fail "still dispatches gaspol-dev:spec-reviewer: $hits"

grep -q '^| `agents/spec-reviewer.md`' CLAUDE.md && fail "CLAUDE.md file table still lists agents/spec-reviewer.md"
grep -q '^- \*\*spec-reviewer\*\*' README.md && fail "README.md agent list still names spec-reviewer"
grep -q '(`spec-reviewer`)' docs/rubric-model-switching.md && fail "rubric still has a spec-reviewer row"

n=$(ls agents/*.md | wc -l | tr -d ' ')
grep -q "+ $n agents" README.md || fail "README.md agent count is not $n"
grep -q "+ $n agents" CLAUDE.md || fail "CLAUDE.md agent count is not $n"

# positive control: the reviewer that replaced it exists
[ -f skills/gaspol-parallel/task-reviewer-prompt.md ] || fail "task-reviewer-prompt.md missing — test would pass on an empty repo"

[ "$F" -eq 0 ] && echo "ALL PASS" || { echo "$F FAIL"; exit 1; }
