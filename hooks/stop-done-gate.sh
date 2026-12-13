#!/bin/zsh
# Stop hook: Claude may not claim "done" while the work is not committed or the
# gaspol ledger is older than the last commit.
#
# Why: Ali had to ask "kok gak ada commit dan update ledger?" on 2026-10-18,
# 10-21 and 10-23. A prose rule did not stop it; a Stop hook can.
#
# Blocks (exit 2, reason on stderr) only when ALL of these hold:
#   1. cwd is in a git work tree that has .gaspol/progress/PROGRESS-*.md
#   2. the last assistant message claims completion (selesai, beres, done, ...). A message
#      that says the work is unfinished ("belum selesai", "masih berjalan", "not done yet"),
#      or a conditional one ("saat build selesai"), is a status report, not a claim (IDS-27)
#   3. tracked or new files outside .gaspol/ and .claude/ are uncommitted,
#      OR the newest OPEN ledger (last line not "NEXT: DONE") is older than HEAD's commit time.
#      When the branch or the HEAD subject names a ticket, only that ticket's ledger counts.
#      The stale-ledger half only counts when HEAD is this session's own commit: one made
#      by another session in a shared checkout is not this session's to record
# Asking a question mid-work, or a repo without a gaspol ledger, is never blocked.
# Never blocks twice in a row (stop_hook_active), and at most twice per session and HEAD,
# so a commit Ali forbade cannot loop. Each block costs a whole extra turn.
# Any internal error exits 0: a broken gate must not trap the session.

INPUT="$(cat 2>/dev/null)"
eval "$(printf '%s' "$INPUT" | python3 -c '
import json, shlex, sys
try:
    d = json.load(sys.stdin)
except Exception:
    d = {}
for k in ("cwd", "transcript_path", "session_id", "stop_hook_active"):
    print("H_%s=%s" % (k.upper(), shlex.quote(str(d.get(k) or ""))))
' 2>/dev/null)" || exit 0

[ "$H_STOP_HOOK_ACTIVE" = "True" ] && exit 0

CWD="${H_CWD:-$PWD}"
ROOT="$(git -C "$CWD" rev-parse --show-toplevel 2>/dev/null)" || exit 0
LEDGERS=("$ROOT"/.gaspol/progress/PROGRESS-*.md(N.om))
[ ${#LEDGERS} -eq 0 ] && exit 0

# Newest OPEN ledger. A closed one (last non-empty line ends "NEXT: DONE", the rule
# skills/gaspol-execute/scripts/scan-active-ledgers uses) belongs to a finished
# ticket: a later commit has nothing to record there. Without this skip, every
# unticketed commit after a ticket closed was blocked over that ticket's ledger.
# Tickets this work names. Only an id whose prefix belongs to a ledger here counts,
# so "UTF-8" or "SHA-256" in a subject is not a ticket.
NAMED=()
for T in $( { git -C "$ROOT" symbolic-ref --short -q HEAD; git -C "$ROOT" log -1 --format=%s; } 2>/dev/null \
            | tr '[:lower:]' '[:upper:]' | grep -oE '[A-Z][A-Z0-9]*-[0-9]+' ); do
  KNOWN=("$ROOT"/.gaspol/progress/PROGRESS-${T%-*}-*.md(N))
  [ ${#KNOWN} -gt 0 ] && NAMED+=("PROGRESS-$T.md")
done
LEDGER=""
for L in "${LEDGERS[@]}"; do
  [ ${#NAMED} -gt 0 ] && (( ! ${NAMED[(Ie)${L:t}]} )) && continue
  LAST="$(grep -v '^[[:space:]]*$' "$L" 2>/dev/null | tail -1)"
  if [[ "$LAST" == *NEXT:* ]]; then
    TRAIL="${LAST##*NEXT:}"; TRAIL="${TRAIL//[[:space:]]/}"
    [ "$TRAIL" = "DONE" ] && continue
  fi
  LEDGER="$L"; break
done

# 2. Last assistant message claims completion?
CLAIM="$(python3 - "$H_TRANSCRIPT_PATH" <<'EOF' 2>/dev/null
import json, re, sys
path = sys.argv[1]
last = ""
try:
    for line in open(path, errors="ignore"):
        try:
            d = json.loads(line)
        except Exception:
            continue
        if d.get("type") != "assistant":
            continue
        c = (d.get("message") or {}).get("content")
        if isinstance(c, list):
            t = "".join(b.get("text", "") for b in c if isinstance(b, dict) and b.get("type") == "text")
            if t.strip():
                last = t
except OSError:
    pass
pat = (r"\b(selesai|beres|sudah (di)?kerjakan|sudah jadi|siap (di)?merge|done|completed?|finished|"
       r"all (tests )?pass(ed|ing)?|semua (tes )?lulus)\b")
last = re.sub(r"[*_`]", "", last)
# The message itself says work is still open: a status report.
unfinished = (r"\bbelum\s+(?:[\w-]+\s+){0,3}(?:selesai|beres)\b|"
              r"\b(?:masih|sedang)\s+(?:di)?(?:berjalan|jalan|kerjakan|buat|tulis|periksa|berlangsung)\b|"
              r"\bnot\s+(?:yet\s+)?(?:done|complete|completed|finished)\b|\bstill\s+running\b|\bin\s+progress\b")
# The words before the match, in the same clause, make it negated or conditional.
before = (r"(?:\b(?:tidak|bukan|not)\s+(?:\S+\s+){0,2}|"
          r"\b(?:saat|setelah|sesudah|sampai|kalau|jika|begitu|when|after|until|once|if)\s[^.,;:!?\n]*)$")
claim = not re.search(unfinished, last, re.IGNORECASE) and any(
    not re.search(before, last[:m.start()], re.IGNORECASE)
    for m in re.finditer(pat, last, re.IGNORECASE))
print("yes" if claim else "no")
EOF
)"
[ "$CLAIM" = "yes" ] || exit 0

# 3. What is missing?
REASONS=()
DIRTY="$(git -C "$ROOT" status --porcelain --untracked-files=normal 2>/dev/null \
  | awk '{p=substr($0,4)} p !~ /^"?\.(gaspol|claude)\//' | head -5)"
[ -n "$DIRTY" ] && REASONS+=("Ada perubahan yang belum di-commit:\n$DIRTY")

HEAD_T="$(git -C "$ROOT" log -1 --format=%ct 2>/dev/null)"
LEDGER_T=""
[ -n "$LEDGER" ] && LEDGER_T="$(stat -f %m "$LEDGER" 2>/dev/null || stat -c %Y "$LEDGER" 2>/dev/null)"
# Is HEAD this session's commit? Without this, a merge another session made on a shared
# checkout demanded its ticket's ledger from a session that had committed nothing there.
# HEAD counts as own when its commit time falls within 15 minutes after one of this
# session's git commit/merge calls; a call without a timestamp counts (older logs).
OWN="$(python3 - "$H_TRANSCRIPT_PATH" "$HEAD_T" <<'PYEOF' 2>/dev/null
import json, re, sys
from datetime import datetime
pat = re.compile(r"\bgit\b[^\n;|&]*?\s(commit|merge|cherry-pick|revert|am|rebase)\b")
head_t = int(sys.argv[2] or 0)
own = False
try:
    for line in open(sys.argv[1], errors="ignore"):
        try:
            d = json.loads(line)
        except Exception:
            continue
        if d.get("type") != "assistant":
            continue
        c = (d.get("message") or {}).get("content")
        for b in c if isinstance(c, list) else []:
            if not (isinstance(b, dict) and b.get("type") == "tool_use"
                    and pat.search(str((b.get("input") or {}).get("command", "")))):
                continue
            try:
                t = datetime.fromisoformat(str(d["timestamp"]).replace("Z", "+00:00")).timestamp()
            except (KeyError, ValueError):
                own = True
                continue
            if t - 5 <= head_t <= t + 900:
                own = True
except OSError:
    pass
print("yes" if own else "no")
PYEOF
)"
if [ "$OWN" = "yes" ] && [ -n "$HEAD_T" ] && [ -n "$LEDGER_T" ] && [ "$HEAD_T" -gt $((LEDGER_T + 60)) ]; then
  REASONS+=("Ledger ${LEDGER:t} belum diperbarui sejak commit terakhir ($(git -C "$ROOT" log -1 --format='%h %s' | cut -c1-60)).")
fi
[ ${#REASONS} -eq 0 ] && exit 0

# Loop guard: at most 2 blocks per session + HEAD.
KEY="$(printf '%s' "${H_SESSION_ID:-nosession}-$(git -C "$ROOT" rev-parse --short HEAD 2>/dev/null)" | tr -cd 'A-Za-z0-9-')"
CNT_FILE="${TMPDIR:-/tmp}/stop-done-gate-$KEY"
CNT=$(cat "$CNT_FILE" 2>/dev/null || echo 0)
[ "$CNT" -ge 2 ] && exit 0
echo $((CNT + 1)) > "$CNT_FILE" 2>/dev/null

{
  print "stop-done-gate: kamu menyatakan selesai, tapi:"
  for r in "${REASONS[@]}"; do print -- "- $r"; done
  if [ -n "$LEDGER" ]; then
    print "Commit pekerjaannya dan perbarui ${LEDGER#$ROOT/} (status fase + hash commit) sebelum bilang selesai."
  else
    print "Commit pekerjaannya sebelum bilang selesai."
  fi
  print "Kalau Ali melarang commit, sebutkan itu dengan jelas di jawabanmu."
} >&2
exit 2
