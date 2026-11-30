#!/usr/bin/env bash
# gate-budget (IDS-27): the whole-ticket limit on expensive gates, and the code-based freshness check.
# Real case: one ticket ran plan-verifier seven times, because the cap was prose, was per gate, and
# every commit invalidated every gate that had already passed.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
B="$ROOT/skills/gaspol-finish/scripts/gate-budget"
W="$(mktemp -d)"; OUT="$(mktemp)"; trap 'rm -rf "$W" "$OUT"' EXIT
F=0
is() { if [ "$2" = "$3" ]; then echo "PASS: $1"; else echo "FAIL: $1 (got '$2', expected '$3')"; F=$((F+1)); fi; }
rc() { "$@" >"$OUT" 2>&1; echo $?; }

[ -x "$B" ] || { echo "FAIL: gate-budget missing or not executable"; exit 1; }
cd "$W" && git init -q && git config user.email t@example.invalid && git config user.name t || exit 1
mkdir -p src docs/plans sub; echo .gaspol/ > .gitignore; echo a > src/a; git add -A; git commit -qm init
S="$(git rev-parse HEAD)"

for g in plan-verifier senior-qa review; do
  is "$g first run allowed" "$(rc "$B" spend T-1 $g)" 0
  is "$g second run refused" "$(rc "$B" spend T-1 $g)" 1
done
for g in full-suite fix-round; do
  is "$g run 1" "$(rc "$B" spend T-1 $g)" 0
  is "$g run 2" "$(rc "$B" spend T-1 $g)" 0
  is "$g run 3 refused" "$(rc "$B" spend T-1 $g)" 1
done
echo b > src/b; git add -A; git commit -qm more
is "a new commit does not refill the budget" "$(rc "$B" spend T-1 plan-verifier)" 1
is "a subdirectory shares the budget" "$(cd sub && rc "$B" spend T-1 plan-verifier)" 1
is "another ticket has its own budget" "$(rc "$B" spend T-2 plan-verifier)" 0
is "T-1 is not a prefix match of T-10" "$(rc "$B" spend T-10 plan-verifier)" 0
is "owner approval allows one extra run" "$(rc "$B" spend T-1 plan-verifier --owner 'owner asked for one more')" 0
is "owner approval covers one run only" "$(rc "$B" spend T-1 plan-verifier)" 1
is "empty owner reason refused" "$(rc "$B" spend T-1 plan-verifier --owner '  ')" 3
is "unknown gate is UNKNOWN" "$(rc "$B" spend T-1 nonsense)" 3
is "path in ticket is UNKNOWN" "$(rc "$B" spend ../x review)" 3
is "no arguments is UNKNOWN" "$(rc "$B")" 3
"$B" show T-1 > "$OUT"
is "show prints the owner reason" "$(grep -c 'owner asked for one more' "$OUT")" 1
is "the record stays out of git status" "$(git status --porcelain)" ""
mkdir -p .gaspol/budget/T-9.tsv
is "unreadable record is UNKNOWN, never a fresh budget" "$(rc "$B" spend T-9 review)" 3

is "code changed since sha: not fresh" "$(rc "$B" fresh "$S")" 1
S="$(git rev-parse HEAD)"
is "same sha: fresh" "$(rc "$B" fresh "$S")" 0
echo p > docs/plans/p.md; echo c > CLAUDE.md; git add -A; git commit -qm docs
is "only plan and root CLAUDE.md changed: fresh" "$(rc "$B" fresh "$S")" 0
echo x > src/CLAUDE.md; git add -A; git commit -qm nested
is "a nested CLAUDE.md is not neutral" "$(rc "$B" fresh "$S")" 1
S="$(git rev-parse HEAD)"; echo z >> src/a
is "dirty code: not fresh" "$(rc "$B" fresh "$S")" 1
git checkout -q src/a; echo n > src/new
is "untracked code: not fresh" "$(rc "$B" fresh "$S")" 1
rm src/new; git mv src/b docs/plans/b.md
is "staged rename out of code: not fresh" "$(rc "$B" fresh "$S")" 1
git commit -qm move
is "code renamed into a neutral path: not fresh" "$(rc "$B" fresh "$S")" 1
is "bad sha is UNKNOWN" "$(rc "$B" fresh nope)" 3
git checkout -q -b side "$S"; echo q > src/q; git add -A; git commit -qm side; Q="$(git rev-parse HEAD)"; git checkout -q -
is "sha from another branch is UNKNOWN" "$(rc "$B" fresh "$Q")" 3
cd / || exit 1
is "outside git is UNKNOWN" "$(rc "$B" spend T-1 review)" 3

if [ $F -eq 0 ]; then echo "test-gate-budget: ALL PASS"; else echo "$F failed"; exit 1; fi
