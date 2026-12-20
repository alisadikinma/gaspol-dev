#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.." || exit 1
F=0
flat() { tr '\n' ' ' < "$1" | tr -s ' '; }
has() { case "$(flat "$1")" in *"$2"*) echo "PASS: $1: $2" ;; *) echo "FAIL: $1 lacks: $2"; F=$((F+1)) ;; esac; }
no()  { case "$(flat "$1")" in *"$2"*) echo "FAIL: $1 still says: $2"; F=$((F+1)) ;; *) echo "PASS: $1 dropped: $2" ;; esac; }
EXE=skills/gaspol-execute/SKILL.md
REF=skills/gaspol-execute/references/pre-execution.md
AUTO=skills/gaspol-auto/SKILL.md
for f in "$EXE" "$REF" "$AUTO"; do
  [ "$f" = "$EXE" ] && continue
  has "$f" "Never commit a plan's work to main or master"
  has "$f" "detached HEAD"
  has "$f" '## Keputusan saat jalan'
  has "$f" "already exists"
  has "$f" "git branch --show-current"
done
has "$EXE" "Step 0b"
SZ=$(wc -c < "$EXE")
if [ "$SZ" -lt 18000 ]; then echo "PASS: execute SKILL.md $SZ bytes < 18000"; else echo "FAIL: execute SKILL.md is $SZ bytes, not under 18000"; F=$((F+1)); fi
[ "$F" -eq 0 ] && echo "ALL PASS" || { echo "$F FAIL"; exit 1; }
