#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.." || exit 1
F=0
flat() { tr '\n' ' ' < "$1" | tr -s ' '; }
has() { case "$(flat "$1")" in *"$2"*) echo "PASS: $1: $2" ;; *) echo "FAIL: $1 lacks: $2"; F=$((F+1)) ;; esac; }
no()  { case "$(flat "$1")" in *"$2"*) echo "FAIL: $1 still says: $2"; F=$((F+1)) ;; *) echo "PASS: $1 dropped: $2" ;; esac; }
R=skills/gaspol-finish/references/worktree-cleanup.md
S=skills/gaspol-finish/SKILL.md
has $R 'status --porcelain --ignored --untracked-files=all'
has $R 'collapses'
has $R '.gaspol/brainstorm'
has $R 'All four clean'
has $R 'No answer'
no  $R 'All three clean'
has $S 'references/worktree-cleanup.md'
SZ=$(wc -c < $S | tr -d ' ')
if [ "$SZ" -lt 18000 ]; then echo "PASS: $S $SZ bytes"; else echo "FAIL: $S is $SZ bytes, not under 18000"; F=$((F+1)); fi
[ "$F" -eq 0 ] && echo "ALL PASS" || { echo "$F FAIL"; exit 1; }
