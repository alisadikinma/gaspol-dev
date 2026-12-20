#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.." || exit 1
F=0
flat() { tr '\n' ' ' < "$1" | tr -s ' '; }
has() { case "$(flat "$1")" in *"$2"*) echo "PASS: $1: $2" ;; *) echo "FAIL: $1 lacks: $2"; F=$((F+1)) ;; esac; }
no()  { case "$(flat "$1")" in *"$2"*) echo "FAIL: $1 still says: $2"; F=$((F+1)) ;; *) echo "PASS: $1 dropped: $2" ;; esac; }
S=skills/gaspol-worktree/SKILL.md
has "$S" 'merge-base --is-ancestor "$SRC_HEAD" HEAD'
has "$S" 'wt_path'
has "$S" 'git check-ignore -q "$LOCATION"'
has "$S" 'One worktree per repo'
no "$S" 'path="$LOCATION'
no "$S" '|| git check-ignore -q worktrees'
# finish review: the missing-commit listing must run in the new worktree, and 1a must set wt_path
has skills/gaspol-worktree/SKILL.md 'git -C "$wt_path" log --oneline HEAD..'
has skills/gaspol-worktree/SKILL.md 'set `wt_path` to its directory'
no  skills/gaspol-worktree/SKILL.md "(from the source checkout)"
no  skills/gaspol-parallel/SKILL.md "two-stage review"
[ "$F" -eq 0 ] && echo "ALL PASS" || { echo "$F FAIL"; exit 1; }
