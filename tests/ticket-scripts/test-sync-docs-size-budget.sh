#!/usr/bin/env bash
# test-sync-docs-size-budget.sh — CLAUDE.md gets an index row, per-ticket detail gets its own file
#
# CLAUDE.md is loaded into every session. When gaspol-sync-docs appended one
# "as built" section per ticket, one project's CLAUDE.md grew from 1 KB to 117 KB
# (~30k tokens per session) in two weeks. This pins the rule that stops it.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
S="$REPO_ROOT/skills/gaspol-sync-docs/SKILL.md"

fail() { echo "FAIL: $*" >&2; exit 1; }

echo "test-sync-docs-size-budget: the budget and the detail-file rule are in the skill..."
python3 - "$S" <<'PYEOF' || fail "gaspol-sync-docs lost a size-budget claim: without it every ticket appends a section that every later session pays for"
import sys
text = " ".join(open(sys.argv[1], encoding="utf-8").read().split())
claims = [
    "## Size Budget — detail goes to docs, CLAUDE.md gets an index row",
    "CLAUDE.md stays under 15 KB",
    "Per-ticket detail never goes into CLAUDE.md.",
    "CLAUDE.md gets ONE index row pointing at it",
    "docs/as-built/<TICKET>-<topic>.md",
    "Never record Mode 1 as complete while silently growing a file that is over budget.",
]
missing = [c for c in claims if c not in text]
for c in missing:
    print("missing:", c)
sys.exit(1 if missing else 0)
PYEOF

echo "test-sync-docs-size-budget: Mode 1 picks the target file before it drafts the diff..."
python3 - "$S" <<'PYEOF' || fail "Mode 1 drafts its diff before choosing CLAUDE.md vs the detail file"
import sys
text = " ".join(open(sys.argv[1], encoding="utf-8").read().split())
mode1 = text.split("### Mode 1")[1].split("### Mode 2")[0]
pick = mode1.find("Pick the target file (Size Budget, below)")
diff = mode1.find("Generate update diff")
sys.exit(0 if 0 <= pick < diff else 1)
PYEOF

echo "PASS: test-sync-docs-size-budget"
