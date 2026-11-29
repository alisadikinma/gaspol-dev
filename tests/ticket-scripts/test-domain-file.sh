#!/usr/bin/env bash
# test-domain-file.sh — the DOMAIN.md contract reference carries every mandatory clause (IDS-25)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REF="$REPO_ROOT/skills/_shared/domain-file.md"

fail() { echo "FAIL: $*" >&2; exit 1; }
note() { echo "  ok — $*"; }

# near <file> <anchor regex> <partner regex> [window] — whole-file proximity, case-insensitive.
# grep matches one line at a time and a wrapped sentence splits the pair, so this is Python.
near() {
    python3 - "$1" "$2" "$3" "${4:-300}" <<'PYNEAR'
import re, sys
text = open(sys.argv[1], encoding="utf-8").read().lower()
anchor, partner, win = sys.argv[2].lower(), sys.argv[3].lower(), int(sys.argv[4])
ok = any(re.search(partner, text[max(0, m.start() - win):m.end() + win])
         for m in re.finditer(anchor, text))
sys.exit(0 if ok else 1)
PYNEAR
}

[ -f "$REF" ] || fail "skills/_shared/domain-file.md missing"

# Whitespace-normalised copy: a wrapped phrase must still match as one string.
NORM="$(mktemp)"; trap 'rm -f "$NORM"' EXIT
tr '\n' ' ' < "$REF" | tr -s ' \t' ' ' > "$NORM"

has() { grep -qiF -- "$1" "$NORM" || fail "domain-file.md does not carry: $1"; }

echo "test-domain-file: location, sections, labels..."
has 'docs/qa/DOMAIN.md'
for s in 'Business flows' 'Roles and permissions' 'States and transitions' 'Calculation and limit rules' 'Domain UX standards'; do has "$s"; done
has 'FLOW-<n>'
for l in '[industry: <url>]' '[project: <path>]' '[owner]' '[owner: <note>]'; do has "$l"; done
has 'status: draft'
has 'status: approved'
note "location, five sections and four labels present"

echo "test-domain-file: draft procedure..."
has 'gaspol-research'
has 'notebooklm'
near "$NORM" 'public URL' 'never uploaded' || fail "public URL is not stated near 'never uploaded'"
near "$NORM" 'research-tools: UNKNOWN' 'STOP' || fail "research-tools: UNKNOWN is not stated near STOP"
has 'created once'
note "draft procedure and security rail present"

echo "test-domain-file: update, conflict, draft never blocks, shift-left..."
has 'RULE-NEW'
has 'CONFLICT'
near "$NORM" 'status: draft' 'BLOCKING' || fail "status: draft is not stated near BLOCKING"
near "$NORM" '## Domain rules touched' 'given' || fail "## Domain rules touched is not stated near given"
note "update, conflict, draft rule and shift-left present"

echo "test-domain-file: the proximity helper's own positive control..."
near "$NORM" 'public URL' 'definitely-not-in-this-file-xyzzy' \
    && fail "near() matched a string that is not in the file — every assertion using it is vacuous"
echo "  ok — near() can fail"

echo "test-domain-file: PASS"
