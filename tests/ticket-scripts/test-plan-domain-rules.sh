#!/usr/bin/env bash
# test-plan-domain-rules.sh — gaspol-plan copies touched domain rules into phase Verification (IDS-25)
#
# A spec's `## Domain rules touched` rows are only a contract if a phase carries each one.
# The body holds one pointer line (it has ~20 bytes of headroom under the 18,000 ceiling);
# the rule lives in references/plan-details.md. Text assertions: they catch the rule
# vanishing, not a planner ignoring it.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
BODY="${PLAN_BODY:-$REPO_ROOT/skills/gaspol-plan/SKILL.md}"
DETAILS="${PLAN_DETAILS:-$REPO_ROOT/skills/gaspol-plan/references/plan-details.md}"

fail() { echo "FAIL: $*" >&2; exit 1; }
note() { echo "  ok — $*"; }

# has <file> <fixed string>: exact phrase present
has() { grep -qF -- "$2" "$1"; }
# hasp: same, but a positive control first proves grep -F reads a real file
hasp() { has "$1" "$2"; }

# positive control: the matcher must find a phrase that is certainly there, and miss one that is not
has "$BODY" "Verification" || fail "control: matcher cannot find 'Verification' in body — wrong file?"
! has "$BODY" "zz-no-such-phrase-zz" || fail "control: matcher matched a phrase that cannot exist"
note "positive control"

hasp "$BODY" "Domain rules touched" || fail "gaspol-plan does not mention Domain rules touched"
note "body names Domain rules touched"

# pointer must sit next to plan-details.md (within the pointer line)
grep -F "Domain rules touched" "$BODY" | grep -qF "plan-details.md" \
  || fail "body mention of Domain rules touched does not point at plan-details.md"
note "pointer names plan-details.md"

hasp "$DETAILS" "Domain rules touched" || fail "plan-details.md lacks Domain rules touched"
hasp "$DETAILS" 'RULE-<n>: <then>' || fail "plan-details.md lacks the 'RULE-<n>: <then>' line format"
hasp "$DETAILS" "DROPPED" || fail "plan-details.md does not name DROPPED for an unassigned rule"
note "details carry the rule, the format and DROPPED"

grep -F "DROPPED" "$DETAILS" | grep -qiE "no phase|assigned to no phase|incomplete" \
  || fail "DROPPED is not tied to a rule assigned to no phase"
note "DROPPED tied to unassigned rule"

size=$(wc -c < "$BODY")
[ "$size" -le 18000 ] || fail "body is $size bytes, over 18000"
note "body $size bytes"
echo "PASS"
