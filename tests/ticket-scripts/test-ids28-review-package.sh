#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.." || exit 1
F=0
flat() { tr '\n' ' ' < "$1" | tr -s ' '; }
has() { case "$(flat "$1")" in *"$2"*) echo "PASS: $1: $2" ;; *) echo "FAIL: $1 lacks: $2"; F=$((F+1)) ;; esac; }
no()  { case "$(flat "$1")" in *"$2"*) echo "FAIL: $1 still says: $2"; F=$((F+1)) ;; *) echo "PASS: $1 dropped: $2" ;; esac; }

RP="$(pwd)/skills/gaspol-parallel/scripts/review-package"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
cd "$T" || exit 1
git init -q . && git config user.email t@t && git config user.name t
echo a > f; git add f; git commit -qm "first"
FIRST="$(git rev-parse HEAD)"
echo b >> f; git commit -qam "second subject" -m "Why: keeps X"

OUT="$(bash "$RP" "$FIRST" HEAD)"; RC=$?
if [ "$RC" -ne 0 ] || [ ! -s "$OUT" ]; then echo "FAIL: review-package rc=$RC out=$OUT"; F=$((F+1))
else has "$OUT" "Why: keeps X"; fi
case "$(cat "$OUT" 2>/dev/null)" in *"Why: keeps X"*) ;; *) echo "FAIL: package lacks commit body" ;; esac

bash "$RP" HEAD~1 HEAD >/dev/null 2>&1; RC=$?
[ "$RC" -eq 3 ] && echo "PASS: HEAD~1 refused exit 3" || { echo "FAIL: HEAD~1 exit $RC, want 3"; F=$((F+1)); }

TREE="$(git rev-parse HEAD^{tree})"
ERR="$(bash "$RP" "$TREE" HEAD 2>&1 >/dev/null)"; RC=$?
if [ "$RC" -eq 2 ] && case "$ERR" in *"bad BASE"*) true ;; *) false ;; esac; then echo "PASS: tree BASE exit 2 bad BASE"
else echo "FAIL: tree BASE exit $RC err=$ERR"; F=$((F+1)); fi

cd - >/dev/null
[ "$F" -eq 0 ] && echo "ALL PASS" || { echo "$F FAIL"; exit 1; }
