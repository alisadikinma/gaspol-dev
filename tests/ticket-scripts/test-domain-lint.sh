#!/usr/bin/env bash
# test-domain-lint.sh — exit states and rule coverage of
#                       skills/gaspol-verify/scripts/domain-lint (IDS-25 Phase A)
#
# Every fixture is written into a mktemp -d directory and removed on exit. Nothing
# here touches the real repository.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
LINT="$REPO_ROOT/skills/gaspol-verify/scripts/domain-lint"

fail() { echo "FAIL: $*" >&2; exit 1; }

[ -x "$LINT" ] || fail "domain-lint not found or not executable: $LINT"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

PASS=0
OUT=""
RC=0

# run_lint <args...> — captures stdout+stderr into $OUT and the exit code into $RC.
run_lint() {
    set +e
    OUT="$("$LINT" "$@" 2>&1)"
    RC=$?
    set -e
}

expect() { # <label> <want-rc> <needle> -- uses $OUT/$RC from the last run_lint
    label="$1"; want="$2"; needle="$3"
    [ "$RC" -eq "$want" ] || fail "$label: expected exit $want, got $RC. Output: $OUT"
    if [ -n "$needle" ]; then
        case "$OUT" in
            *"$needle"*) ;;
            *) fail "$label: output lacks '$needle'. Output: $OUT" ;;
        esac
    fi
    PASS=$((PASS + 1))
    echo "ok   $label"
}

# fx <name> — fixture path under $WORK; content from stdin.
fx() { cat > "$WORK/$1"; echo "$WORK/$1"; }

APPROVED_BODY='# Domain

status: approved — 2026-11-29

## Rules

- **RULE-1** A shipment cannot be delivered twice. [industry: https://example.com/a]
- **RULE-2** Drivers sign on handover. [project: docs/flow.md]
- **FLOW-1** Handover then invoice. [owner]
'

# 1. valid approved
f="$(printf '%s' "$APPROVED_BODY" | fx approved.md)"
run_lint "$f"
expect "valid approved" 0 "domain-lint: OK — 3 rule(s), status approved — 2026-11-29"

# 2. valid draft
f="$(fx draft.md <<'EOF2'
status: draft

- **RULE-1** A thing. [owner]
EOF2
)"
run_lint "$f"
expect "valid draft" 0 "domain-lint: OK — 1 rule(s), status draft"

# 3. spaced hyphen date accepted
f="$(fx spaced.md <<'EOF2'
status: approved - 2026-11-29

- **RULE-1** A thing. [owner]
EOF2
)"
run_lint "$f"
expect "approved with spaced hyphen" 0 "status approved — 2026-11-29"

# 4. missing status
f="$(fx nostatus.md <<'EOF2'
- **RULE-1** A thing. [owner]
EOF2
)"
run_lint "$f"
expect "missing status" 1 "domain-lint: BLOCKING"

# 5. two status lines
f="$(fx twostatus.md <<'EOF2'
status: draft
status: approved — 2026-11-29

- **RULE-1** A thing. [owner]
EOF2
)"
run_lint "$f"
expect "two status lines" 1 "domain-lint: BLOCKING"

# 6. duplicate id
f="$(fx dup.md <<'EOF2'
status: draft

- **RULE-1** A. [owner]
- **RULE-1** B. [owner]
EOF2
)"
run_lint "$f"
expect "duplicate RULE id" 1 "RULE-1"

# 7. no label
f="$(fx nolabel.md <<'EOF2'
status: draft

- **RULE-4** A with no source.
EOF2
)"
run_lint "$f"
expect "rule with no label" 1 "RULE-4"

# 8. two labels
f="$(fx twolabels.md <<'EOF2'
status: draft

- **RULE-5** A. [owner] [project: docs/x.md]
EOF2
)"
run_lint "$f"
expect "rule with two labels" 1 "RULE-5"

# 9. industry without URL
f="$(fx indnourl.md <<'EOF2'
status: draft

- **RULE-6** A. [industry:]
EOF2
)"
run_lint "$f"
expect "[industry:] with no URL" 1 "RULE-6"

# 10. industry ftp
f="$(fx indftp.md <<'EOF2'
status: draft

- **RULE-7** A. [industry: ftp://x]
EOF2
)"
run_lint "$f"
expect "[industry: ftp://x]" 1 "RULE-7"

# 11. rule line inside a fence ignored (it has no label: would BLOCK if parsed)
f="$(fx fenced.md <<'EOF2'
status: draft

- **RULE-1** Real. [owner]

```text
- **RULE-2** Inside fence, no label
status: approved — 2026-01-01
```

~~~~
- **RULE-3** Inside tilde fence
~~~~
EOF2
)"
run_lint "$f"
expect "rules inside fences ignored" 0 "1 rule(s)"

# 12. zero rules
f="$(fx zero.md <<'EOF2'
status: draft

just prose
EOF2
)"
run_lint "$f"
expect "zero rules" 1 "domain-lint: BLOCKING"

# 13. empty file
: > "$WORK/empty.md"
run_lint "$WORK/empty.md"
expect "empty file" 3 "domain-lint: UNKNOWN"

# 14. directory
mkdir "$WORK/adir"
run_lint "$WORK/adir"
expect "directory" 3 "domain-lint: UNKNOWN"

# 15. absent
run_lint "$WORK/nope/DOMAIN.md"
expect "absent path" 4 "domain-lint: N/A — no DOMAIN.md at $WORK/nope/DOMAIN.md"

# 16. CRLF == LF
printf '%s' "$APPROVED_BODY" | sed 's/$/\r/' > "$WORK/crlf.md"
run_lint "$WORK/crlf.md"
expect "CRLF same as LF" 0 "domain-lint: OK — 3 rule(s), status approved — 2026-11-29"

# 17. owner note accepted
f="$(fx ownernote.md <<'EOF2'
status: draft

- **RULE-1** A. [owner: playbook-finance]
EOF2
)"
run_lint "$f"
expect "[owner: note] accepted" 0 "1 rule(s)"

# 18. coverage: @RULE-12 must not cover RULE-1
f="$(fx cov.md <<'EOF2'
status: approved — 2026-11-29

- **RULE-1** A. [owner]
- **RULE-2** B. [owner]
- **RULE-12** C. [owner]
EOF2
)"
mkdir -p "$WORK/tests1"
printf '# covers @RULE-1\n' > "$WORK/tests1/a.sh"
printf '# covers @RULE-12\n' > "$WORK/tests1/b.sh"
run_lint --coverage "$f" "$WORK/tests1"
expect "coverage RULE-1 vs RULE-12" 0 "rule-coverage: 2/3 — untested: RULE-2"

# 19. coverage on a draft
f="$(fx covdraft.md <<'EOF2'
status: draft

- **RULE-1** A. [owner]
EOF2
)"
run_lint --coverage "$f" "$WORK/tests1"
expect "coverage on draft" 0 "n/a"

# 20. coverage: absent DOMAIN.md is 4, empty is 3
run_lint --coverage "$WORK/nope/DOMAIN.md" "$WORK/tests1"
expect "coverage absent" 4 "N/A"
run_lint --coverage "$WORK/empty.md" "$WORK/tests1"
expect "coverage empty" 3 "UNKNOWN"

# --- fix round 1 ---------------------------------------------------------

# 22. coverage boundary: a dir holding ONLY @RULE-12 must leave RULE-1 untested.
# (Case 18 cannot prove this: RULE-1 is covered there by its own @RULE-1.)
f="$(fx covb.md <<'EOF2'
status: approved — 2026-11-29

- **RULE-1** A. [owner]
- **RULE-12** B. [owner]
EOF2
)"
mkdir -p "$WORK/tests2"
printf '# covers @RULE-12\n' > "$WORK/tests2/only12.sh"
run_lint --coverage "$f" "$WORK/tests2"
expect "coverage boundary: only @RULE-12" 0 "rule-coverage: 1/2 — untested: RULE-1"

# 23. a DOMAIN.md named x=y is read, not taken for an awk assignment. The path must
# be RELATIVE: only a bare "x=y" looks like an assignment, an absolute path does not.
mkdir -p "$WORK/eq"
printf '%s' "$APPROVED_BODY" > "$WORK/eq/x=y"
set +e
# stdin is /dev/null so a regression (awk reading "x=y" as an assignment, then stdin)
# yields an empty parse and FAILS here, instead of hanging the suite on the terminal.
OUT="$(cd "$WORK/eq" && "$LINT" "x=y" </dev/null 2>&1)"
RC=$?
set -e
expect "file named x=y" 0 "OK — 3 rule(s)"

# 24. impossible status dates
f="$(fx badmonth.md <<'EOF2'
status: approved — 2026-99-99

- **RULE-1** A. [owner]
EOF2
)"
run_lint "$f"
expect "status date 2026-99-99" 1 "calendar date"
f="$(fx badday.md <<'EOF2'
status: approved — 2026-12-00

- **RULE-1** A. [owner]
EOF2
)"
run_lint "$f"
expect "status date 2026-12-00" 1 "calendar date"

# 25. empty [project:] / [owner:] text
f="$(fx emptyproj.md <<'EOF2'
status: draft

- **RULE-8** A. [project:]
EOF2
)"
run_lint "$f"
expect "[project:] with no path" 1 "RULE-8"
f="$(fx emptyown.md <<'EOF2'
status: draft

- **RULE-9** A. [owner:   ]
EOF2
)"
run_lint "$f"
expect "[owner:] with blank note" 1 "RULE-9"

# 26. --coverage on an invalid file (two status lines) is BLOCKING, never 0
f="$(fx covbad.md <<'EOF2'
status: approved — 2026-11-29
status: draft

- **RULE-1** A. [owner]
EOF2
)"
run_lint --coverage "$f" "$WORK/tests1"
expect "coverage on two-status file" 1 "domain-lint: BLOCKING"

# 27. UTF-8 BOM before status. status: must be line 1, directly after the BOM: a
# fixture starting with a heading puts the BOM on the heading, and the case then
# passes with the strip removed (re-review round 1).
printf '\357\273\277status: approved — 2026-11-29\n\n- **RULE-1** A. [owner]\n' > "$WORK/bom.md"
run_lint "$WORK/bom.md"
expect "UTF-8 BOM before status" 0 "domain-lint: OK — 1 rule(s), status approved — 2026-11-29"

# 28. unclosed fence
# Written with printf: an unbalanced backtick run inside $(... <<heredoc) breaks
# bash 3.2's parser.
f="$WORK/unclosed.md"
printf 'status: draft\n\n- **RULE-1** A. [owner]\n\n%s\n- **RULE-2** hidden forever. [owner]\n' '```text' > "$f"
run_lint "$f"
expect "unclosed fence" 1 "unclosed code fence"

# 29. --coverage argument errors
f="$WORK/approved.md"
run_lint --coverage "$f"
expect "coverage with no tests dir" 3 "UNKNOWN"
run_lint --coverage "$f" "$WORK/no-such-tests-dir"
expect "coverage with missing tests dir" 3 "UNKNOWN"

# 21. --self-test
run_lint --self-test
expect "--self-test" 0 "PASS"

echo "test-domain-lint: $PASS checks passed"
