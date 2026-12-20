#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.." || exit 1
F=0
flat() { tr '\n' ' ' < "$1" | tr -s ' '; }
has() { case "$(flat "$1")" in *"$2"*) echo "PASS: $1: $2" ;; *) echo "FAIL: $1 lacks: $2"; F=$((F+1)) ;; esac; }
no()  { case "$(flat "$1")" in *"$2"*) echo "FAIL: $1 still says: $2"; F=$((F+1)) ;; *) echo "PASS: $1 dropped: $2" ;; esac; }
O=skills/gaspol-finish/references/offers.md
S=skills/gaspol-finish/SKILL.md
P=skills/gaspol-plan/references/phase-template.md
has "$O" '## Deferred'
has "$O" 'Utang terbuka'
has "$O" '--body-file'
has "$O" 'None.'
has "$S" '## Deferred'
no "$O" '"feat: '
no "$P" '"feat: '
SZ=$(wc -c < "$S")
if [ "$SZ" -lt 18000 ]; then echo "PASS: SKILL.md $SZ bytes"; else echo "FAIL: SKILL.md $SZ bytes >= 18000"; F=$((F+1)); fi
[ "$F" -eq 0 ] && echo "ALL PASS" || { echo "$F FAIL"; exit 1; }
