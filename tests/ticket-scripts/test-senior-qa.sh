#!/usr/bin/env bash
# test-senior-qa.sh — the Senior QA agent and its protocol carry every mandatory RULE (IDS-25 Phase D)
#
# Markdown IS the executed surface here: the agent file and the protocol are instructions another
# model follows, so a flipped word ("never BLOCKING" -> "BLOCKING") changes behaviour and no
# compiler notices. Every rule is therefore pinned by its OWN exact sentence, case-sensitive, and the
# owner's browser wording is pinned LINE BY LINE. Loose near() pairs were not used for rules: one
# word matching somewhere else in the file would let a deleted rule pass.
#
# The second half of this file mutates temp copies of both files and requires each mutation to make
# the pins above FAIL. A pin that survives its own mutation is a pin that does not bite.
#
# SENIOR_QA_PROTOCOL / SENIOR_QA_AGENT override the two paths; the mutation pass uses them.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
AGENT="${SENIOR_QA_AGENT:-$REPO_ROOT/agents/senior-qa.md}"
PROTO="${SENIOR_QA_PROTOCOL:-$REPO_ROOT/skills/_shared/senior-qa.md}"

fail() { echo "FAIL: $*" >&2; exit 1; }
note() { echo "  ok — $*"; }

[ -f "$AGENT" ] || fail "agents/senior-qa.md missing"
[ -f "$PROTO" ] || fail "skills/_shared/senior-qa.md missing"

# Whitespace-normalised copies: a wrapped sentence must still match as one string.
NORMA="$(mktemp)"; NORMP="$(mktemp)"; OWNER="$(mktemp)"
trap 'rm -f "$NORMA" "$NORMP" "$OWNER"' EXIT
tr '\n' ' ' < "$AGENT" | tr -s ' \t' ' ' > "$NORMA"
tr '\n' ' ' < "$PROTO" | tr -s ' \t' ' ' > "$NORMP"

# Exact phrase, case-SENSITIVE: a mutation that flips "never" to "always" must not pass.
hasa() { grep -qF -- "$1" "$NORMA" || fail "agents/senior-qa.md does not carry: $1"; }
has()  { grep -qF -- "$1" "$NORMP" || fail "skills/_shared/senior-qa.md does not carry: $1"; }

echo "test-senior-qa: agent frontmatter..."
[ "$(head -n1 "$AGENT")" = "---" ] || fail "agent file does not open with a frontmatter fence"
CLOSE="$(awk 'NR>1 && /^---$/ {print NR; exit}' "$AGENT")"
[ -n "$CLOSE" ] || fail "agent frontmatter fence is never closed"
FM="$(sed -n "2,$((CLOSE - 1))p" "$AGENT")"
printf '%s\n' "$FM" | grep -qxF 'name: senior-qa' || fail "frontmatter lacks 'name: senior-qa'"
printf '%s\n' "$FM" | grep -q '^description: ".\+"$' || fail "frontmatter lacks a quoted description"
printf '%s\n' "$FM" | grep -qxF 'model: opus' || fail "frontmatter lacks exactly 'model: opus'"
printf '%s\n' "$FM" | grep -qxF 'effort: high' || fail "frontmatter lacks exactly 'effort: high'"
printf '%s\n' "$FM" | grep -qvE '^(name|description|model|effort):' \
    && fail "frontmatter carries a line that is not name/description/model/effort"
grep -qxF '<!-- model-tier: judge — read by skills/gaspol-verify/scripts/model-gate -->' "$AGENT" \
    || fail "agent file lacks its 'model-tier: judge' line"
note "fence closed; name, description, model: opus, effort: high, model-tier: judge"

echo "test-senior-qa: agent body..."
hasa 'Read `skills/_shared/senior-qa.md` first and follow it exactly.'
hasa 'This agent never writes test files.'
hasa 'This agent never closes the browser.'
hasa 'This agent never dispatches agents; refutation is done by the caller.'
hasa '`senior-qa: BLOCKING @ <sha> — regression <RULE-ids>` (a red domain pre-run, no finding),'
hasa '`senior-qa: BLOCKING @ <sha> — regression <RULE-ids>; <ids>` (a red pre-run and findings),'
hasa 'The caller does not dispatch you on a draft; if you are given one anyway, return `senior-qa: not run — DOMAIN.md not approved` and explore nothing.'
hasa 'Mark every BUSINESS finding and every UX-4 finding `needs refutation`.'
hasa 'The verdict line is provisional until the caller has refuted.'
hasa 'This agent never commits.'
hasa 'The verified cases go back in the shape of `skills/_shared/domain-specs.md` section 1.'
hasa 'BLOCKING only for a BUSINESS finding or a confirmed UX-4 finding that survives the refuter.'
hasa 'A finding with no id or no screenshot is dropped.'
note "role, protocol pointer, no-test-files, no-close, no-commit, output contract, BLOCKING rule"

echo "test-senior-qa: protocol tier and inputs..."
grep -qxF '<!-- model-tier: judge — read by skills/gaspol-verify/scripts/model-gate -->' "$PROTO" \
    || fail "protocol lacks its 'model-tier: judge' header line"
has 'model-tier: judge'
has '`DOMAIN.md` path and its `domain-lint` line'
has 'The spec path.'
has '`BASE..HEAD`'
has 'the `detect-app-target` lane line'
has 'The app URL the orchestrator started.'
has 'The domain pre-run result'
has 'The headed browser window is already open. You must not close it.'
has 'A missing input is reported, never guessed.'
has 'A `domain-lint` line that does not start with `domain-lint: OK` means stop'
has 'The ticket id, which names the evidence folder `.gaspol/qa/<TICKET>/`.'
has 'A red domain pre-run is a verdict, not a stop. A red domain-prerun → verdict BLOCKING with those ids; still explore the remaining touched rules.'
note "the eight inputs, the stop rule on a bad lint line and the red pre-run rule"

echo "test-senior-qa: hard limits in BOTH files..."
hl() { has "$1"; hasa "$1"; }
hl 'Drive only the app URL the orchestrator passed in section 1.'
hl 'Never connect to a production host and never use production credentials.'
hl 'Never send screenshots, page content, test data or DOMAIN.md to any external service (no web search, no NotebookLM, no upload).'
hl 'The comparable-products oracle comes from your own knowledge, never from web research.'
hl 'The only network fetch allowed is the pinned axe-core file.'
hl 'The only path you write is `.gaspol/qa/<TICKET>/` (gitignored). Every screenshot and every `evidence:` path points there.'
note "six hard limits pinned exactly in the protocol and in the agent"

echo "test-senior-qa: the eight steps..."
has '1. **Select.**'
has '2. **Derive cases.**'
has '3. **Drive the app.**'
has '4. **UX pass.**'
has '5. **Evidence.**'
has '6. **Propose rules.**'
has '7. **Oracles.**'
has '8. **Return verified cases.**'
has 'happy path, boundary values, forbidden role, skipped state, empty or malformed input'
# v1.36.2: Claude in Chrome when the orchestrator names it (IDS-29)
has 'Playwright MCP for web (or Claude in Chrome when the orchestrator passes `browser: claude-in-chrome`), mobile-mcp for mobile'
has 'if axe cannot load there, record `axe: not run — <reason>`'
has 'No device or app that cannot be started means `not run`, never a pass.'
has "Nielsen's 10 heuristics"
has 'the UX standards in `DOMAIN.md`'
has 'severity 0–4'
has 'Propose a rule for new behaviour in the diff that no rule covers, as `RULE-NEW-<n>`.'
note "all eight steps named; case kinds, lanes, UX inputs and RULE-NEW pinned"

echo "test-senior-qa: the axe method Phase C proved..."
has 'in the Playwright MCP tool `browser_run_code_unsafe`'
has "async (page) => { const src = await (await fetch('https://cdn.jsdelivr.net/npm/axe-core@4.14.1/axe.min.js')).text(); await page.evaluate(src); const r = await page.evaluate(async () => (await axe.run()).violations); return r; }"
has 'The returned value comes back as `### Result`.'
has 'works with and without a page CSP'
has '`page.addScriptTag({ url })` and `page.addScriptTag({ content })` are both blocked by a page CSP'
has 'Use `page.addScriptTag({ url })` only on a page with no CSP, and only when Node has no network.'
has 'Both fail: record `a11y: not run — <error verbatim>`, never a pass.'
has 'Passing axe does not mean accessible.'
has 'most issues still need manual checks'
note "primary method verbatim, the CSP fact, the fallback, the not-run line and the axe limit"

echo "test-senior-qa: finding format and drop rule..."
has '<id> | <class> | steps | expected | actual | <screenshot>'
has 'A finding with no id, or no screenshot, is dropped.'
has '`UX-<screen>-<n>`: `<screen>` is a short lowercase name of the screen, for example `UX-checkout-1`.'
has 'The class column decides blocking, never the id prefix.'
has 'The screenshot path points into `.gaspol/qa/<TICKET>/`.'
note "finding format and the drop rule"

echo "test-senior-qa: the six classes and what each may do..."
has '| `BUSINESS` | an approved rule is violated | BLOCKING, after the refuter |'
has '| `UX-4` | severity 4, a user cannot complete the task | BLOCKING when the refuter confirms it |'
has '| `UX-3` | severity 3 | never BLOCKING; the orchestrator appends it to `## Utang terbuka` with the screenshot path |'
has '| `UX-0..2` | severity 0 to 2 | never BLOCKING; listed in the report only, recorded nowhere else |'
has '| `CONFLICT` | `DOMAIN.md` and the spec disagree | never BLOCKING; the owner rules |'
has '| `ORACLE-<kind>` | a consistency oracle disagrees | advisory, never BLOCKING |'
has '| `PROPOSED` | new behaviour no rule covers: `RULE-NEW-<n>` | advisory; the owner approves it into `DOMAIN.md` |'
has 'A `CONFLICT` finding is never BLOCKING.'
has 'The adjudication in `fix-loop.md` may not overrule an approved rule without the owner.'
has 'An `ORACLE-<kind>` finding is advisory and never BLOCKING.'
has 'Every `UX-4` finding goes to the refuter before it can BLOCK.'
note "six classes, their consequences, and the CONFLICT / ORACLE / UX-4 rules"

echo "test-senior-qa: oracles..."
has 'FEW HICCUPPS'
has "Bolton's FEW HICCUPPS"
has 'history, product, comparable products, standards, purpose'
has 'Each disagreement is an `ORACLE-<kind>` finding.'
note "five oracle kinds and the ORACLE-<kind> naming"

echo "test-senior-qa: draft DOMAIN.md..."
has 'With `status: draft`, every finding is advisory and never BLOCKING.'
has 'A draft is never a pass: the orchestrator records `senior-qa: not run — DOMAIN.md not approved` and does not dispatch the agent.'
has 'The orchestrator does not dispatch the agent on a `status: draft` DOMAIN.md.'
has 'A lint line carrying `status draft` that reaches the agent anyway is the same stop'
note "a draft makes every finding advisory; the orchestrator records not-run and does not dispatch"

echo "test-senior-qa: refutation..."
has "A subagent cannot dispatch subagents. Refutation is the orchestrator's step, not the agent's."
has 'The agent never refutes and never dispatches agents.'
has 'It marks each BUSINESS finding and each UX-4 finding `needs refutation` and returns.'
has 'The orchestrator (`gaspol-qa`) dispatches one refuter per BUSINESS finding and per UX-4 finding marked `needs refutation`'
has 'The verdict line is final only after this step.'
has 'the pattern of `gaspol-review` Step 2.5'
has '`model: "opus"`'
has 'Default to REFUTED if the refuter cannot build a concrete case that the finding is real.'
has 'Refuted → dropped.'
has 'Unverifiable → kept (fail-safe).'
has 'A refuted UX-4 finding is dropped like any refuted finding. An unverifiable UX-4 finding is kept (fail-safe) and blocks.'
note "one refuter per BUSINESS and UX-4 finding, default REFUTED, unverifiable kept"

echo "test-senior-qa: mobile..."
has 'claude mcp add mobile-mcp -- npx -y @mobilenext/mobile-mcp@latest'
has 'https://github.com/mobile-next/mobile-mcp, checked 2026-11-29'
has '/plugin marketplace add mobile-next/mobile-mcp'
has '/plugin install mobile-mcp@mobile-mcp'
has 'record the mobile flows as `not run — mobile-mcp not installed`'
has 'The adb states come from `skills/_shared/live-app-check.md`'
note "mobile-mcp install line, plugin alternative, not-run line, adb states pointer"

echo "test-senior-qa: ledger states..."
has '`senior-qa: PASS @ <sha>`'
has '`senior-qa: BLOCKING @ <sha> — <ids>`'
has '`<ids>` lists the rule ids and any `UX-<screen>-<n>` ids'
has '`senior-qa: BLOCKING @ <sha> — regression <RULE-ids>`'
has '`senior-qa: BLOCKING @ <sha> — regression <RULE-ids>; <ids>`'
has 'regression ids before the `;`, surviving finding ids after it, for example `regression RULE-3; RULE-12, UX-checkout-1`'
has 'A red pre-run is held until the refuters have ruled, and the orchestrator writes ONE final line'
has 'The failed ids are every id on both sides of the `;`.'
has 'the domain pre-run was red and no finding survived; `<RULE-ids>` lists the `RULE-<n>` tags that failed'
has '`senior-qa: not run — <reason>`'
has '`senior-qa: N/A — <reason>`'
has 'The reason after the dash is mandatory and an empty one is refused.'
has 'The agent runs once per ticket. After a fix the orchestrator checks the failed ids only'
has 'Without that proof it is not pre-existing.'
note "four ledger lines, mandatory reason, re-run scope and the reuse rule"

echo "test-senior-qa: the verified cases pointer..."
has 'the shape in [domain-specs.md](domain-specs.md), section 1'
has 'A case whose `expect:` was not observed is not returned.'
note "verified cases point at domain-specs.md and carry only observed values"

echo "test-senior-qa: browser rules..."
has 'The browser window is never closed and never reopened'
has 'At most 2 runs of any step; a step re-run counts toward that limit.'
has 'A failed step: stop, find the cause, then fix. Do not guess another locator and run again.'
cat > "$OWNER" <<'OWNERRULES'
- **Headed, bukan headless.** Ali menonton. Headless ditolak, juga untuk debug/ulang uji.
- **Satu jendela browser untuk seluruh sesi.** Dibuka SEKALI, kecil di pojok layar, dan TIDAK PERNAH ditutup lalu dibuka lagi — tidak per tes, tidak per spec, tidak saat tes gagal, tidak saat ulang uji.
- Tes gagal = BERHENTI menjalankan, cari penyebabnya dulu (baca error, DOM, kode komponen), baru perbaiki. Dilarang menebak-ganti locator lalu jalankan lagi.
- Jangan pakai timeout panjang (60 detik) untuk menunggu teks; tunggu elemen yang pasti ada.
- Isi panel layar belah, modal tertanam, dan sejenisnya = iframe: cari lewat `frameLocator`, bukan halaman utama.
OWNERRULES
n_owner=0
while IFS= read -r line; do
    [ -n "$line" ] || continue
    n_owner=$((n_owner + 1))
    grep -qxF -- "$line" "$PROTO" || fail "owner rule line missing or altered in the protocol: ${line:0:70}..."
done < "$OWNER"
[ "$n_owner" -eq 5 ] || fail "expected 5 owner rule lines, read $n_owner — the heredoc in this test changed"
note "browser rules and all $n_owner owner lines present verbatim"

echo "test-senior-qa: what it does NOT do..."
has 'This role never writes test files; the exec-tier writer does.'
has 'It does not check a rule that is absent from `DOMAIN.md`, except as an advisory oracle.'
has 'It does not guarantee coverage.'
note "the three limits are stated"

# ---------------------------------------------------------------------------------------------
# Mutation pass. Skipped when this script is itself the child of a mutation run.
# ---------------------------------------------------------------------------------------------
if [ -z "${SENIOR_QA_NO_MUTATE:-}" ]; then
    echo "test-senior-qa: mutation pass — every mutation must make the pins above FAIL..."
    MDIR="$(mktemp -d)"
    trap 'rm -f "$NORMA" "$NORMP" "$OWNER"; rm -rf "$MDIR"' EXIT

    # mutate <which: agent|proto> <name> <from> <to> — one planted defect in a temp copy.
    mutate() {
        local which="$1" name="$2" from="$3" to="$4" src
        cp "$AGENT" "$MDIR/agent.md"; cp "$PROTO" "$MDIR/proto.md"
        if [ "$which" = agent ]; then src="$MDIR/agent.md"; else src="$MDIR/proto.md"; fi
        python3 - "$src" "$from" "$to" <<'PYMUT' || fail "mutation '$name': the text to mutate is not in the file (the mutation table is stale)"
import re, sys
path, old, new = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(path, encoding="utf-8").read()
# A space in the target matches any whitespace run, so a sentence wrapped across lines still mutates.
pat = re.compile(r"\s+".join(re.escape(w) for w in old.split(" ")))
if not pat.search(text):
    sys.exit(1)
open(path, "w", encoding="utf-8").write(pat.sub(lambda m: new, text, count=1))
PYMUT
        if SENIOR_QA_NO_MUTATE=1 SENIOR_QA_AGENT="$MDIR/agent.md" SENIOR_QA_PROTOCOL="$MDIR/proto.md" \
            bash "${BASH_SOURCE[0]}" >/dev/null 2>&1; then
            fail "mutation SURVIVED (the pins do not bite): $name"
        fi
        echo "  ok — killed: $name"
    }

    mutate proto  'CONFLICT loses never BLOCKING'    'A `CONFLICT` finding is never BLOCKING.' 'A `CONFLICT` finding is BLOCKING.'
    mutate proto  'ORACLE flips to BLOCKING'         'An `ORACLE-<kind>` finding is advisory and never BLOCKING.' 'An `ORACLE-<kind>` finding is BLOCKING.'
    mutate proto  'ORACLE row flips advisory'        '| advisory, never BLOCKING |' '| BLOCKING |'
    mutate proto  'screenshot-or-dropped rule gone'  'A finding with no id, or no screenshot, is dropped.' 'A finding with no screenshot is kept.'
    mutate proto  'UX-4 refuter rule flipped'        'Every `UX-4` finding goes to the refuter before it can BLOCK.' 'A `UX-4` finding BLOCKS at once.'
    mutate proto  'UX-4 row BLOCKS without refuter'  'BLOCKING when the refuter confirms it' 'BLOCKING'
    mutate proto  'draft no longer advisory'         'every finding is advisory and never BLOCKING.' 'findings may BLOCK.'
    mutate proto  'refuter default flipped'          'Default to REFUTED if' 'Default to CONFIRMED if'
    mutate proto  'unverifiable dropped, not kept'   'Unverifiable → kept (fail-safe).' 'Unverifiable → dropped.'
    mutate proto  'axe limit removed'                'Passing axe does not mean accessible.' 'Passing axe means accessible.'
    mutate proto  'axe primary method altered'       'await page.evaluate(src);' 'await page.addScriptTag({ content: src });'
    mutate proto  'axe not-run line weakened'        'never a pass.'  'counts as a pass.'
    mutate proto  'mobile install line altered'      'npx -y @mobilenext/mobile-mcp@latest' 'npx -y mobile-mcp'
    mutate proto  'mobile not-run reason dropped'    'not run — mobile-mcp not installed' 'not run'
    mutate proto  'pre-existing without proof'       'Without that proof it is not pre-existing.' ''
    mutate proto  'hard limit: production hosts'     'Never connect to a production host and never use production credentials.' 'Production hosts are fine to test.'
    mutate proto  'hard limit: external services'    'to any external service (no web search, no NotebookLM, no upload)' 'to NotebookLM when useful'
    mutate proto  'hard limit: web research oracle'  'never from web research.' 'also from web research.'
    mutate proto  'hard limit: network fetch'        'The only network fetch allowed is the pinned axe-core file.' 'Any network fetch is allowed.'
    mutate proto  'hard limit: drive only app url'   'Drive only the app URL the orchestrator passed in section 1.' 'Drive any URL that helps.'
    mutate proto  'hard limit: evidence path'        'The only path you write is `.gaspol/qa/<TICKET>/` (gitignored).' 'Write wherever convenient.'
    mutate proto  'evidence folder input dropped'    'The ticket id, which names the evidence folder `.gaspol/qa/<TICKET>/`.' 'Nothing else.'
    mutate proto  'UX id form dropped'               '`UX-<screen>-<n>`: `<screen>` is a short lowercase name' 'a UX id is optional: `<screen>` is a short lowercase name'
    mutate proto  'id prefix decides blocking'       'The class column decides blocking, never the id prefix.' 'The id prefix decides blocking.'
    mutate proto  'BLOCKING ids exclude UX ids'      'lists the rule ids and any `UX-<screen>-<n>` ids' 'lists the rule ids'
    mutate proto  'red pre-run is only a note'       'A red domain-prerun → verdict BLOCKING with those ids; still explore the remaining touched rules.' 'A red domain-prerun is ignored.'
    mutate proto  'regression ledger row dropped'    '`senior-qa: BLOCKING @ <sha> — regression <RULE-ids>`' '`senior-qa: regression`'
    mutate proto  'lint line stop weakened'          'does not start with `domain-lint: OK`' 'is not OK-ish'
    mutate proto  'draft: orchestrator not agent'    'the orchestrator records `senior-qa: not run — DOMAIN.md not approved` and does not dispatch the agent' 'the orchestrator may record a pass'
    mutate proto  'draft is dispatched after all'    'The orchestrator does not dispatch the agent on a `status: draft` DOMAIN.md.' 'The orchestrator dispatches the agent on a draft.'
    mutate proto  'combined regression row dropped'  '`senior-qa: BLOCKING @ <sha> — regression <RULE-ids>; <ids>`' '`senior-qa: BLOCKING @ <sha> — regression`'
    mutate proto  'red pre-run written at once'      'A red pre-run is held until the refuters have ruled' 'A red pre-run is written at once'
    mutate proto  're-run ignores both sides'        'The failed ids are every id on both sides of the `;`.' 'The failed ids are the regression ids.'
    mutate agent  'agent draft: explores anyway'     'return `senior-qa: not run — DOMAIN.md not approved` and explore nothing.' 'explore it as usual.'
    mutate agent  'agent combined line dropped'      '`senior-qa: BLOCKING @ <sha> — regression <RULE-ids>; <ids>` (a red pre-run and findings),' 'other`,'
    mutate proto  'axe unpinned version'             'axe-core@4.14.1/axe.min.js' 'axe-core@4/axe.min.js'
    mutate proto  'UX-4 unverifiable dropped'        'An unverifiable UX-4 finding is kept (fail-safe) and blocks.' 'An unverifiable UX-4 finding is dropped.'
    mutate agent  'agent hard limit: production'     'Never connect to a production host and never use production credentials.' 'Production is fine.'
    mutate agent  'agent hard limit: external'       'to any external service (no web search, no NotebookLM, no upload)' 'to NotebookLM when useful'
    mutate agent  'agent hard limit: web oracle'     'never from web research.' 'also from web research.'
    mutate agent  'agent hard limit: network fetch'  'The only network fetch allowed is the pinned axe-core file.' 'Any fetch is fine.'
    mutate agent  'agent hard limit: app url'        'Drive only the app URL the orchestrator passed in section 1.' 'Drive any URL.'
    mutate agent  'agent hard limit: evidence path'  'The only path you write is `.gaspol/qa/<TICKET>/` (gitignored).' 'Write anywhere.'
    mutate proto  'agent may run again'              'The agent runs once per ticket.' ''
    mutate proto  'owner rule: never closed'         'TIDAK PERNAH ditutup lalu dibuka lagi' 'boleh ditutup lalu dibuka lagi'
    mutate proto  'owner rule: headed'               'Headless ditolak' 'Headless boleh'
    mutate proto  'owner rule: 60 s timeout'         'Jangan pakai timeout panjang (60 detik)' 'Pakai timeout panjang (60 detik)'
    mutate proto  'owner rule: frameLocator'         'cari lewat `frameLocator`' 'cari lewat halaman utama'
    mutate proto  'never closed by this window'      'The browser window is never closed and never reopened' 'The browser window may be closed and reopened'
    mutate proto  'does-not: test files'             'This role never writes test files; the exec-tier writer does.' 'This role writes test files.'
    mutate proto  'domain-specs pointer removed'     '[domain-specs.md](domain-specs.md), section 1' 'the writer'
    mutate proto  'tier line removed'                'model-tier: judge' 'model-tier: nothing'
    mutate proto  'FEW HICCUPPS removed'             "Bolton's FEW HICCUPPS" 'a checklist'
    mutate agent  'agent model flipped'              'model: opus' 'model: sonnet'
    mutate agent  'agent effort dropped'             'effort: high' 'effort: low'
    mutate agent  'agent tier line removed'          'model-tier: judge' 'model-tier: nothing'
    mutate agent  'agent may write tests'            'This agent never writes test files.' 'This agent writes test files.'
    mutate agent  'agent may close the browser'      'This agent never closes the browser.' 'This agent closes the browser when done.'
    mutate agent  'agent may dispatch agents'        'This agent never dispatches agents; refutation is done by the caller.' 'This agent dispatches the refuters.'
    mutate agent  'agent contract drops regression'  'regression <RULE-ids>` (a red domain pre-run, no finding),' 'other`,'
    mutate agent  'agent no longer marks findings'   'Mark every BUSINESS finding and every UX-4 finding `needs refutation`.' 'Drop refuted findings.'
    mutate agent  'agent verdict final without refuter' 'The verdict line is provisional until the caller has refuted.' 'The verdict line is final.'
    mutate proto  'axe return dropped'               'return r; }' '}'
    mutate proto  'axe result no longer surfaces'    'The returned value comes back as `### Result`.' 'The value is lost.'
    mutate proto  'UX-3 no longer recorded'          '| `UX-3` | severity 3 | never BLOCKING; the orchestrator appends it to `## Utang terbuka`' '| `UX-3` | severity 3 | never BLOCKING; ignored'
    mutate proto  'UX-0..2 recorded elsewhere'       'listed in the report only, recorded nowhere else' 'appended to `## Utang terbuka`'
    mutate proto  'UX-3 row BLOCKS'                  '| `UX-3` | severity 3 | never BLOCKING;' '| `UX-3` | severity 3 | BLOCKING;'
    mutate proto  'refutation moved back to agent'   "Refutation is the orchestrator's step, not the agent's." "Refutation is the agent's step."
    mutate proto  'agent may refute itself'          'The agent never refutes and never dispatches agents.' 'The agent refutes its own findings.'
    mutate proto  'needs-refutation mark dropped'    '`needs refutation` and returns.' 'and returns.'
    mutate proto  'orchestrator no longer dispatches' 'The verdict line is final only after this step.' 'The verdict line is final.'
    mutate agent  'agent BLOCKING rule widened'      'BLOCKING only for a BUSINESS finding' 'BLOCKING for any finding'
    note "all mutations killed"
fi

echo "test-senior-qa: the helper's own positive control..."
grep -qF -- 'definitely-not-in-this-file-xyzzy' "$NORMP" \
    && fail "the phrase matcher matched a string that is not in the file — every assertion is vacuous"
echo "  ok — the matcher can fail"
grep -qF -- 'model-tier: judge' "$NORMP" \
    || fail "the phrase matcher cannot succeed on a string that is in the file"
echo "  ok — the matcher can succeed"

echo "test-senior-qa: PASS"
