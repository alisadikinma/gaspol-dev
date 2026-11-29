#!/usr/bin/env bash
# test-domain-specs.sh — the domain test writer protocol carries every mandatory clause (IDS-25)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REF="$REPO_ROOT/skills/_shared/domain-specs.md"
PROMPT="$REPO_ROOT/skills/_shared/domain-spec-writer-prompt.md"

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

[ -f "$REF" ] || fail "skills/_shared/domain-specs.md missing"
[ -f "$PROMPT" ] || fail "skills/_shared/domain-spec-writer-prompt.md missing"

# Whitespace-normalised copies: a wrapped phrase must still match as one string.
NORM="$(mktemp)"; NORMP="$(mktemp)"; trap 'rm -f "$NORM" "$NORMP"' EXIT
tr '\n' ' ' < "$REF" | tr -s ' \t' ' ' > "$NORM"
tr '\n' ' ' < "$PROMPT" | tr -s ' \t' ' ' > "$NORMP"

has()  { grep -qiF -- "$1" "$NORM"  || fail "domain-specs.md does not carry: $1"; }
hasp() { grep -qiF -- "$1" "$NORMP" || fail "domain-spec-writer-prompt.md does not carry: $1"; }

echo "test-domain-specs: verified-case shape..."
for f in 'rule:' 'lane:' 'start:' 'role:' 'steps:' 'expect:' 'evidence:'; do has "$f"; done
has 'RULE-<n>'
has 'web|android|ios'
has 'the locator actually used'
note "all seven fields present, in the shape Phase D emits"

echo "test-domain-specs: locations and tag..."
has 'tests/e2e/domain/<rule-id-lowercase>.spec.ts'
has '.maestro/domain/<rule-id-lowercase>.yaml'
has '@RULE-<n>'
note "both locations and the @RULE- title tag present"

echo "test-domain-specs: assertion and runner rules..."
near "$NORM" 'visibility' 'refused' || fail "visibility is not stated near 'refused'"
has "expected value"
has 'workers: 1'
has 'retries: 0'
has 'headed'
has 'connectOverCDP'
has 'max 2 runs'
near "$NORM" 'maestro' 'one flow at a time' || fail "maestro is not stated near 'one flow at a time'"
note "expected-value rule, visibility refusal and runner rules present"

echo "test-domain-specs: runner absent..."
has '@playwright/test'
has 'package.json'
has 'AskUserQuestion'
has 'domain-specs: not written —'
near "$NORM" 'declined' 'not written' || fail "declined is not stated near 'not written'"
near "$NORM" 'never' 'runner' || fail "never is not stated near 'runner'"
note "runner-absent offer and the not-written ledger line present"

echo "test-domain-specs: changes to expected values, ledger, pre-run..."
near "$NORM" 'healed' 'owner' || fail "healed is not stated near 'owner'"
near "$NORM" 'business bug' 'owner' || fail "business bug is not stated near 'owner'"
has 'domain-specs: written —'
has '@ <sha>'
has '--grep @RULE-'
has 'maestro test .maestro/domain/'
has 'senior-qa: BLOCKING @ <sha> — regression <ids>'
note "healing rule, both ledger lines and the pre-run present"

echo "test-domain-specs: writer prompt..."
head -n1 "$PROMPT" | grep -qxF 'model-tier: exec' \
    || fail "the writer prompt's FIRST line is not exactly 'model-tier: exec'"
hasp 'general-purpose'
hasp 'model: "sonnet"'
hasp 'never edits application code'
hasp 'BLOCKED'
hasp 'DONE'
hasp 'connectOverCDP'
hasp 'workers: 1'
hasp 'retries: 0'
near "$NORMP" 'one window' 'never closed' || fail "one window is not stated near 'never closed'"
near "$NORMP" 'max 2 runs' 'cause' || fail "max 2 runs is not stated near 'cause'"
hasp 'max 4 workers'
hasp 'one heavy command at a time'
note "writer prompt is exec tier and carries the owner's browser and test-run rules"

echo "test-domain-specs: the proximity helper's own positive control..."
near "$NORM" 'visibility' 'definitely-not-in-this-file-xyzzy' \
    && fail "near() matched a string that is not in the file — every assertion using it is vacuous"
echo "  ok — near() can fail"

echo "test-domain-specs: PASS"
