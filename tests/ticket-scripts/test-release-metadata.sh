#!/usr/bin/env bash
# Release metadata agrees everywhere a reader looks, for WHATEVER version .claude-plugin/plugin.json
# says (IDS-29). It used to pin one number and be replaced each release; hotfix releases skipped the
# replacement, so it stayed red from 1.36.1 to 1.37.3 while the README drifted unnoticed.
# History (was test-release-metadata.sh): release metadata for v1.36.0 (the chain that ends: gate-budget, fix-loop, stop-done-gate; IDS-27) agrees everywhere a reader looks, and CLAUDE.md registers every new file and states what
# the release does NOT close. Supersedes test-release-1-35-0.sh (a version pin is replaced, not stacked).
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$REPO_ROOT" || exit 1
FAILED=0
fail() { echo "FAIL: $1"; FAILED=$((FAILED + 1)); }
pass() { echo "PASS: $1"; }
ver_of() { sed -n 's/^[[:space:]]*"version":[[:space:]]*"\([^"]*\)".*/\1/p' "$1" | head -1; }
V="$(ver_of .claude-plugin/plugin.json)"
[ -n "$V" ] || { echo "FAIL: no version in .claude-plugin/plugin.json"; exit 1; }

for pj in .claude-plugin/plugin.json plugin.json; do
  v="$(ver_of "$pj")"; [ "$v" = "$V" ] && pass "$pj version is $V" || fail "$pj version is $v, expected $V"
done
# The sibling of the MAIN checkout, correct from any worktree (a worktree's own ../gaspol-one is wrong).
GASPOL_ONE="$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")/../gaspol-one"
if [ -d "$GASPOL_ONE" ]; then
  mv="$(python3 -c 'import json,sys;print([p["version"] for p in json.load(open(sys.argv[1]+"/.claude-plugin/marketplace.json"))["plugins"] if p["name"]=="gaspol-dev"][0])' "$GASPOL_ONE" 2>/dev/null)"
  [ "$mv" = "$V" ] && pass "marketplace entry is $V" || fail "marketplace entry is '$mv'"
  grep -qE "gaspol-dev\]\(https://github.com/alisadikinma/gaspol-dev\) \| $V \|" "$GASPOL_ONE/README.md" 2>/dev/null \
    && pass "gaspol-one README table is $V" || fail "gaspol-one README table version"
else
  echo "SKIP: gaspol-one not found at $GASPOL_ONE (marketplace and README assertions not run, not counted as passed)"
fi
top="$(grep -m1 '^## \[[0-9]' CHANGELOG.md || true)"   # the newest released entry; [Unreleased] is a placeholder
case "$top" in *"$V"*) pass "CHANGELOG top entry is $V" ;; *) fail "CHANGELOG top is '$top'" ;; esac
grep -q '^## \[1\.35\.0\]' CHANGELOG.md && pass "CHANGELOG still carries 1.35.0" || fail "CHANGELOG lost 1.35.0"
body="$(awk '/^## \[1\.36\.0\]/{f=1;next} /^## \[/{f=0} f' CHANGELOG.md)"
case "$body" in *gate-budget*) pass "CHANGELOG 1.36.0 names gate-budget" ;; *) fail "CHANGELOG 1.36.0 does not name gate-budget" ;; esac
grep -q "badge/version-$V" README.md && pass "README badge $V" || fail "README badge"
grep -q "| \*\*$V\*\* (current)" README.md && pass "README release row $V (current)" || fail "README release row"
[ "$(grep -c '(current)' README.md || true)" = "1" ] && pass "README has exactly one (current)" || fail "README (current) count"
[ "$(sed -n 's/^\*\*Version:\*\* //p' CLAUDE.md | head -1)" = "$V" ] && pass "CLAUDE.md footer $V" || fail "CLAUDE.md footer"

# Counts agree with the disk.
ns="$(find skills -mindepth 2 -maxdepth 2 -name SKILL.md | wc -l | tr -d ' ')"
na="$(find agents -maxdepth 1 -name '*.md' | wc -l | tr -d ' ')"
grep -q "\*\*$ns development skills + $na agents\*\*" CLAUDE.md && pass "CLAUDE.md counts $ns skills + $na agents" || fail "CLAUDE.md counts ($ns skills + $na agents)"
grep -q "^## The $ns skills" README.md && pass "README heading counts $ns skills" || fail "README skill heading ($ns)"
grep -q "skills-$ns-orange" README.md && grep -q "agents-$na-orange" README.md && pass "README badges $ns/$na" || fail "README badges ($ns/$na)"

# CLAUDE.md registers every new surface and states what it does not close.
for needle in 'skills/gaspol-qa/SKILL.md' 'agents/senior-qa.md' 'skills/_shared/senior-qa.md' 'skills/_shared/domain-file.md' \
  'skills/_shared/domain-specs.md' 'skills/gaspol-verify/scripts/domain-lint' 'skills/_shared/domain-spec-writer-prompt.md' \
  '### Senior QA (NEW in v1.35, IDS-25)' 'What this does NOT close' 'mutation testing' 'mobile-mcp' 'D15' 'FEW HICCUPPS' 'Step 2b' \
  'skills/gaspol-finish/scripts/gate-budget' '### The Chain That Ends (NEW in v1.36, IDS-27)'; do
  grep -qF -- "$needle" CLAUDE.md && pass "CLAUDE.md mentions '$needle'" || fail "CLAUDE.md lacks '$needle'"
done
grep -qF '| QA business flow / UX review of the running app | `gaspol-qa` |' CLAUDE.md && pass "CLAUDE.md routing row gaspol-qa" || fail "CLAUDE.md routing row gaspol-qa"

# Public-plugin gate: the Senior QA surfaces name no project, client or private path.
# The private names are NOT spelled here: a public test that lists them leaks them
# itself. They come from a file outside the repo, one term per line, named by
# GASPOL_PRIVATE_TERMS_FILE. The generic patterns (a home-directory path, the zone
# label, the tracker name) stay inline because they name nobody.
QA_SURFACES="skills/gaspol-qa skills/_shared/senior-qa.md skills/_shared/domain-file.md skills/_shared/domain-specs.md skills/_shared/domain-spec-writer-prompt.md agents/senior-qa.md"
if grep -rniE '/(Users|home)/[^/ ]+/|\bwib\b|\bplane\b' $QA_SURFACES >/dev/null; then
  fail "public-plugin gate: a Senior QA file names a home path, zone or tracker"
else pass "public-plugin gate: generic patterns clean"; fi
if [ -z "${GASPOL_PRIVATE_TERMS_FILE:-}" ]; then
  echo "  note: private-name gate not run — GASPOL_PRIVATE_TERMS_FILE unset"
elif [ ! -r "$GASPOL_PRIVATE_TERMS_FILE" ]; then
  fail "private-name gate: GASPOL_PRIVATE_TERMS_FILE set but unreadable: $GASPOL_PRIVATE_TERMS_FILE"
elif grep -v '^[[:space:]]*$' "$GASPOL_PRIVATE_TERMS_FILE" | grep -rniFf - $QA_SURFACES >/dev/null; then
  fail "private-name gate: a Senior QA file names a private term"
else pass "private-name gate clean"; fi
[ "$FAILED" -gt 0 ] && { echo "test-release-metadata: $FAILED failed"; exit 1; }
echo "test-release-metadata: ALL PASS"
