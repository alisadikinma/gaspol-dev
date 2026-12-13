#!/usr/bin/env zsh
# hooks/stop-done-gate.sh (Stop hook): a "done" claim with uncommitted work, or with a ledger older
# than the last commit, is blocked (exit 2). Everything else passes (exit 0).
# Real case: Ali had to ask "kok gak ada commit dan update ledger?" on 2026-10-18, 10-21 and 10-23.
# Not the same as skills/gaspol-verify/scripts/ledger-gate (that one checks a ledger exists).
REPO_ROOT="${0:A:h:h:h}"
GATE="$REPO_ROOT/hooks/stop-done-gate.sh"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
FAILED=0
fail() { echo "FAIL: $1"; FAILED=$((FAILED + 1)); }
pass() { echo "PASS: $1"; }

mk_repo() {  # $1=dir: repo with a gitignored active ledger and one commit
  mkdir -p "$1/.gaspol/progress" "$1/src"
  ( cd "$1" && git init -q && git config user.email t@t && git config user.name t \
    && print ".gaspol/" > .gitignore && print x > src/a.ts && git add -A && git commit -qm init \
    && print "| A | IN PROGRESS |" > .gaspol/progress/PROGRESS-T-1.md )
}
tx() {  # $1=file $2=last assistant text
  python3 -c 'import json,sys; print(json.dumps({"type":"assistant","message":{"content":[{"type":"text","text":sys.argv[2]}]}}))' x "$2" > "$1"
}
gate() {  # $1=repo $2=transcript $3=session -> exit code
  printf '{"hook_event_name":"Stop","cwd":"%s","transcript_path":"%s","session_id":"%s"}' "$1" "$2" "${3:-s$RANDOM$RANDOM}" \
    | zsh "$GATE" >/dev/null 2>"$TMP/err"; print $?
}

tx "$TMP/done.jsonl" "Phase B selesai, semua tes lulus."
# Same claim, preceded by a git commit call of this session at time $2 ("" = no timestamp).
tx_own() {  # $1=file $2=ISO timestamp or ""
  python3 -c 'import json,sys; d={"type":"assistant","message":{"content":[{"type":"tool_use","name":"Bash","input":{"command":"git add -A && git commit -m feat"}}]}}
if sys.argv[1]: d["timestamp"]=sys.argv[1]
print(json.dumps(d))' "$2" > "$1"; cat "$TMP/done.jsonl" >> "$1"
}
tx_own "$TMP/done-own.jsonl" ""
tx_own "$TMP/done-now.jsonl" "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
tx_own "$TMP/done-old.jsonl" "2020-01-01T00:00:00Z"
tx "$TMP/ask.jsonl" "Mau pakai opsi A atau B?"

mk_repo "$TMP/a"; print y >> "$TMP/a/src/a.ts"
[ "$(gate "$TMP/a" "$TMP/done.jsonl")" = 2 ] && pass "done + uncommitted -> blocked" || fail "done + uncommitted not blocked"
grep -q "belum di-commit" "$TMP/err" && pass "reason names the uncommitted files" || fail "reason: $(cat "$TMP/err")"

mk_repo "$TMP/b"; touch -t 202601010000 "$TMP/b/.gaspol/progress/PROGRESS-T-1.md"
(cd "$TMP/b" && print z > src/b.ts && git add -A && git commit -qm feat)
[ "$(gate "$TMP/b" "$TMP/done-own.jsonl")" = 2 ] && pass "done + stale ledger -> blocked" || fail "done + stale ledger not blocked"
# Own session id: $RANDOM inside $(...) repeats in zsh, and repos b and f can share a HEAD sha,
# so a shared id would spend f's loop-guard budget here.
[ "$(gate "$TMP/b" "$TMP/done-now.jsonl" "b-now-$$")" = 2 ] && pass "own commit call just before HEAD -> blocked" || fail "own timestamped commit passed"
# HEAD this session did not make (another session on a shared checkout) is not its ledger debt.
[ "$(gate "$TMP/b" "$TMP/done.jsonl" "b-foreign-$$")" = 0 ] && pass "no commit call in this session -> passes" || fail "foreign commit demanded a ledger: $(cat "$TMP/err")"
[ "$(gate "$TMP/b" "$TMP/done-old.jsonl" "b-old-$$")" = 0 ] && pass "own commit call long before HEAD -> passes" || fail "old own commit demanded a ledger: $(cat "$TMP/err")"

mk_repo "$TMP/c"; (cd "$TMP/c" && print z > src/b.ts && git add -A && git commit -qm feat && print "| B | DONE |" >> .gaspol/progress/PROGRESS-T-1.md)
[ "$(gate "$TMP/c" "$TMP/done.jsonl")" = 0 ] && pass "committed + ledger updated -> passes" || fail "correct work blocked"

[ "$(gate "$TMP/a" "$TMP/ask.jsonl")" = 0 ] && pass "question mid-work -> passes" || fail "question mid-work blocked"

# IDS-26: a ledger whose last line ends "NEXT: DONE" is a closed ticket. A later,
# unticketed commit must not demand that it be updated (seen 2026-11-29: e033f7f was
# blocked twice over PROGRESS-IDS-24.md, closed weeks earlier).
mk_repo "$TMP/e"; print -r -- "- merged — NEXT: DONE" >> "$TMP/e/.gaspol/progress/PROGRESS-T-1.md"
touch -t 202601010000 "$TMP/e/.gaspol/progress/PROGRESS-T-1.md"
(cd "$TMP/e" && print z > src/b.ts && git add -A && git commit -qm chore)
[ "$(gate "$TMP/e" "$TMP/done.jsonl")" = 0 ] && pass "closed ledger + later commit -> passes" || fail "closed ledger blocked: $(cat "$TMP/err")"

# ...but an OPEN ledger still counts even when a closed one is newer on disk.
mk_repo "$TMP/f"; touch -t 202601010000 "$TMP/f/.gaspol/progress/PROGRESS-T-1.md"
(cd "$TMP/f" && print z > src/b.ts && git add -A && git commit -qm feat \
  && print -r -- "- merged — NEXT: DONE" > .gaspol/progress/PROGRESS-T-2.md)
touch -t 202601010000 "$TMP/f/.gaspol/progress/PROGRESS-T-1.md"
[ "$(gate "$TMP/f" "$TMP/done-own.jsonl")" = 2 ] && grep -q "PROGRESS-T-1.md" "$TMP/err" \
  && pass "stale open ledger blocks even behind a newer closed one" || fail "open ledger missed: $(cat "$TMP/err")"

# Closed ledger only, uncommitted work: still blocked, and the reason does not
# tell you to update the closed ledger.
mk_repo "$TMP/g"; print -r -- "- merged — NEXT: DONE" >> "$TMP/g/.gaspol/progress/PROGRESS-T-1.md"; print y >> "$TMP/g/src/a.ts"
[ "$(gate "$TMP/g" "$TMP/done.jsonl")" = 2 ] && ! grep -q "perbarui .gaspol/progress/PROGRESS-T-1.md" "$TMP/err" \
  && pass "closed ledger + uncommitted -> blocked, no ledger demand" || fail "closed+dirty: $(cat "$TMP/err")"

mkdir -p "$TMP/d"; (cd "$TMP/d" && git init -q && print x > f && git add -A && git -c user.email=t@t -c user.name=t commit -qm i && print y >> f)
[ "$(gate "$TMP/d" "$TMP/done.jsonl")" = 0 ] && pass "repo without gaspol ledger -> passes" || fail "repo without ledger blocked"

# IDS-27: a status report is not a "done" claim. One ticket was blocked 27 times, 14 of them on a
# message that said the work was NOT finished. Each block costs a whole extra turn.
n=0
for txt in "**ABS-12 belum selesai.** Agen masih menulis tes." \
           "Phase A selesai dan di-commit. Phase B sedang dikerjakan agen." \
           "Pemeriksaan masih berjalan. Yang sudah selesai: lint." \
           "Saya akan dapat kabar saat build selesai." \
           "Pekerjaan belum benar-benar selesai." \
           "Saya tidak menyatakan T-1 selesai." \
           "This is not done yet." "The suite is still running; lint completed."; do
  n=$((n+1)); tx "$TMP/neg$n.jsonl" "$txt"
  [ "$(gate "$TMP/a" "$TMP/neg$n.jsonl" "neg$n-$$")" = 0 ] && pass "not a claim: $txt" || fail "status report blocked: $txt"
done
# Positive controls: a real claim still blocks, also next to a negated detail.
for txt in "Semua selesai. Belum ada push." "Fitur selesai, tidak ada error." "All done, no failures." \
           "Tidak ada error, semua selesai."; do
  n=$((n+1)); tx "$TMP/pos$n.jsonl" "$txt"
  [ "$(gate "$TMP/a" "$TMP/pos$n.jsonl" "pos$n-$$")" = 2 ] && pass "still a claim: $txt" || fail "real claim passed: $txt"
done

# Already continuing because of a Stop hook: never block the answer to a block.
r=$(printf '{"cwd":"%s","transcript_path":"%s","session_id":"act%s","stop_hook_active":true}' "$TMP/a" "$TMP/done.jsonl" $RANDOM \
  | zsh "$GATE" >/dev/null 2>&1; print $?)
[ "$r" = 0 ] && pass "stop_hook_active -> passes" || fail "blocked twice in a row"

# Another ticket's ledger is not demanded: HEAD names T-2, and only T-1 is open.
mk_repo "$TMP/h"; touch -t 202601010000 "$TMP/h/.gaspol/progress/PROGRESS-T-1.md"
(cd "$TMP/h" && print z > src/b.ts && git add -A && git commit -qm "chore: ticket counter T-2")
[ "$(gate "$TMP/h" "$TMP/done.jsonl")" = 0 ] && pass "HEAD names T-2 -> T-1 ledger not demanded" || fail "foreign ledger demanded: $(cat "$TMP/err")"
# The branch's own ledger still counts, and UTF-8 is not a ticket.
mk_repo "$TMP/i"; touch -t 202601010000 "$TMP/i/.gaspol/progress/PROGRESS-T-1.md"
(cd "$TMP/i" && git checkout -qb t-1-work && print z > src/b.ts && git add -A && git commit -qm "feat: UTF-8 names")
[ "$(gate "$TMP/i" "$TMP/done-own.jsonl")" = 2 ] && pass "branch t-1-work -> stale T-1 ledger still blocks" || fail "own ledger missed"

mkdir -p "$TMP/nogit"
[ "$(gate "$TMP/nogit" "$TMP/done.jsonl")" = 0 ] && pass "cwd outside git -> passes" || fail "non-git cwd blocked"
[ "$(print 'not json' | zsh "$GATE" >/dev/null 2>&1; print $?)" = 0 ] && pass "garbage stdin -> passes" || fail "garbage stdin blocked"

S="loop$RANDOM"
r1=$(gate "$TMP/a" "$TMP/done.jsonl" $S); r2=$(gate "$TMP/a" "$TMP/done.jsonl" $S); r3=$(gate "$TMP/a" "$TMP/done.jsonl" $S)
[ "$r1$r2$r3" = "220" ] && pass "at most 2 blocks per session and HEAD" || fail "loop guard: $r1$r2$r3"
rm -f "${TMPDIR:-/tmp}"/stop-done-gate-$S-*

grep -q 'stop-done-gate.sh' "$REPO_ROOT/hooks/hooks.json" && pass "registered as Stop hook" || fail "not in hooks.json"

[ "$FAILED" -eq 0 ] && echo "ALL PASS" || { echo "$FAILED FAILED"; exit 1; }
