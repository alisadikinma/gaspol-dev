#!/usr/bin/env bash
# gaspol-receive-review was deleted 2026-11-29: zero invocations across every
# recorded session since v1.0. gaspol's reviews are run by its own agents
# (gaspol-review, the refuter, plan-verifier), none of which called it.
# The failure this guards is a deleted skill that still has a routing row, a hook
# line or a pressure case naming it: the router would send work to a skill that
# no longer exists.
set -u
REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$REPO_ROOT" || exit 1
SELF="tests/ticket-scripts/test-receive-review-removed.sh"
FAILS=0
fail() { echo "FAIL: $1" >&2; FAILS=$((FAILS + 1)); }

# (a) the directory and its pressure prompt are gone
[ -e skills/gaspol-receive-review ] && fail "skills/gaspol-receive-review still exists"
[ -e tests/pressure/prompts/receive-review-wrong-feedback.txt ] \
  && fail "tests/pressure/prompts/receive-review-wrong-feedback.txt still exists"

# (b) no live file names it
hits="$(grep -rlnE "gaspol-receive-review|receive-review-wrong-feedback" \
          skills agents hooks rules tests README.md docs/*.md 2>/dev/null | grep -v -x "$SELF")"
if [ -n "$hits" ]; then
  while IFS= read -r f; do fail "$f still mentions gaspol-receive-review"; done <<< "$hits"
fi

# (c) CLAUDE.md has no table row, routing row or section for it
row="$(grep -nE '^\| `skills/gaspol-receive-review|^\| Received code review feedback|^### Receiving Review Feedback' CLAUDE.md)"
[ -n "$row" ] && fail "CLAUDE.md still carries a gaspol-receive-review row or section: $row"

# (d) no route in the router surfaces
for f in hooks/session-start.sh skills/using-gaspol/SKILL.md rules/AGENTS.md; do
  r="$(grep -niE 'received review feedback' "$f")"
  [ -n "$r" ] && fail "$f still lists a received-review-feedback route"
done

# (e) positive control: the review skill it pointed from still exists
[ -f skills/gaspol-review/SKILL.md ] \
  || fail "skills/gaspol-review/SKILL.md missing, test would pass on an empty repo"

if [ "$FAILS" -gt 0 ]; then echo "test-receive-review-removed: $FAILS failure(s)" >&2; exit 1; fi
echo "test-receive-review-removed: PASS"
