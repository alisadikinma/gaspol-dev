#!/usr/bin/env bash
# test-brainstorm-domain.sh — brainstorm offers DOMAIN.md and writes touched rules (IDS-25 Phase G)
#
# Text assertions over SKILL.md. They cannot prove the agent obeys the line;
# they catch the offer or the section quietly disappearing.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
SKILL="$REPO_ROOT/skills/gaspol-brainstorm/SKILL.md"

fail() { echo "FAIL: $*" >&2; exit 1; }
note() { echo "  ok — $*"; }

# near <file> <anchor regex> <partner regex> [window] — whole-file proximity
# (grep matches one line at a time; a wrapped sentence splits the pair).
near() {
    python3 - "$1" "$2" "$3" "${4:-200}" <<'PYNEAR'
import re, sys
text = open(sys.argv[1], encoding="utf-8").read().lower()
anchor, partner, win = sys.argv[2].lower(), sys.argv[3].lower(), int(sys.argv[4])
ok = any(re.search(partner, text[max(0, m.start() - win):m.end() + win])
         for m in re.finditer(anchor, text))
sys.exit(0 if ok else 1)
PYNEAR
}

# section <file> <start regex> <end regex> — print lines from start heading up to (excluding) end heading
section() {
    awk -v s="$2" -v e="$3" '$0 ~ s {on=1; next} on && $0 ~ e {exit} on {print}' "$1"
}

# Positive control: near() must accept a close pair and reject a far one.
CTRL="$(mktemp)"; trap 'rm -f "$CTRL"' EXIT
printf 'alpha beta\n' > "$CTRL"
near "$CTRL" "alpha" "beta" 50 || fail "near() control: rejected a close pair"
printf 'alpha %0300d beta\n' 0 > "$CTRL"
near "$CTRL" "alpha" "beta" 50 && fail "near() control: accepted a far pair"
note "near() helper control passes"

[ -f "$SKILL" ] || fail "gaspol-brainstorm SKILL.md is missing"

echo "test-brainstorm-domain: Phase 0 offers DOMAIN.md..."
P0="$(section "$SKILL" '^## Phase 0:' '^## Phase 0\.5:')"
[ -n "$P0" ] || fail "could not extract the Phase 0 section"
echo "$P0" | grep -qF 'docs/qa/DOMAIN.md' \
    || fail "gaspol-brainstorm Phase 0 does not mention docs/qa/DOMAIN.md"
note "Phase 0 names docs/qa/DOMAIN.md"
echo "$P0" | grep -qF 'AskUserQuestion' \
    || fail "Phase 0 DOMAIN.md line does not offer via AskUserQuestion"
printf '%s\n' "$P0" > "$CTRL"
near "$CTRL" 'business flow' 'update' 250 \
    || fail "Phase 0 does not tie 'update' to a changed business flow"
near "$CTRL" 'domain\.md' 'never|unasked|only offer|offer' 250 \
    || fail "Phase 0 does not say the file is offered, not written unasked"
note "Phase 0 offers creation and update, via AskUserQuestion"
echo "$P0" | grep -qF 'skills/_shared/domain-file.md' \
    || fail "Phase 0 does not point at skills/_shared/domain-file.md"
note "Phase 0 points at domain-file.md"

echo "test-brainstorm-domain: Phase 6 writes touched rules..."
P6="$(section "$SKILL" '^## Phase 6' '^## Never-matches-zzz')"
echo "$P6" | grep -qF '## Domain rules touched' \
    || fail "Phase 6 does not mention '## Domain rules touched'"
printf '%s\n' "$P6" > "$CTRL"
near "$CTRL" 'domain rules touched' 'approved' 300 \
    || fail "Phase 6 does not condition the section on an approved DOMAIN.md"
near "$CTRL" 'domain rules touched' 'shift-left|item 10|domain-file\.md' 300 \
    || fail "Phase 6 does not point at domain-file.md item 10"
note "Phase 6 writes the section only for an approved DOMAIN.md, in the domain-file.md format"

echo "test-brainstorm-domain: PASS"
