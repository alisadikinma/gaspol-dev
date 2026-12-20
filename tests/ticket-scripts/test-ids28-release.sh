#!/usr/bin/env bash
# IDS-28: release 1.37.0 — superpowers v7.1.0 adoption. Pins the version surfaces this repo owns,
# the changelog entry and its not-adopted list, and the CLAUDE.md rows for the new files.
# The gaspol-one marketplace manifest is bumped at publish time, in that repo — not pinned here.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.." || exit 1
F=0
flat() { tr '\n' ' ' < "$1" | tr -s ' '; }
has() { case "$(flat "$1")" in *"$2"*) echo "PASS: $1: $2" ;; *) echo "FAIL: $1 lacks: $2"; F=$((F+1)) ;; esac; }
no()  { case "$(flat "$1")" in *"$2"*) echo "FAIL: $1 still says: $2"; F=$((F+1)) ;; *) echo "PASS: $1 dropped: $2" ;; esac; }

has CHANGELOG.md "## [1.37.0]"
has CHANGELOG.md "obra/superpowers v7.1.0 (MIT)"
has CHANGELOG.md "receiving-code-review"
# versions must agree across the three surfaces this repo owns (pinning one number breaks every bump)
V=$(sed -n 's/.*"version": "\([0-9.]*\)".*/\1/p' .claude-plugin/plugin.json | head -1)
has plugin.json "\"version\": \"$V\""
has CLAUDE.md "**Version:** $V"
has CHANGELOG.md "## [$V]"
has CLAUDE.md "skills/gaspol-parallel/task-reviewer-prompt.md"
has CLAUDE.md "skills/gaspol-finish/references/worktree-cleanup.md"
# file-table rows only: the IDS-20 history further down names the old prompt on purpose
no  CLAUDE.md "| Spec compliance reviewer template |"
no  CLAUDE.md "| Code quality reviewer template |"
for t in branch-guard worktree finish-cleanup pr-body review-package one-reviewer; do
  [ -f "tests/ticket-scripts/test-ids28-$t.sh" ] || { echo "FAIL: test-ids28-$t.sh missing"; F=$((F+1)); }
done

[ "$F" -eq 0 ] && echo "ALL PASS" || { echo "$F FAIL"; exit 1; }
