#!/usr/bin/env bash
# test-domain-specs.sh — the domain test writer protocol carries every mandatory RULE (IDS-25)
#
# Round 1 of the review mutated 11 rule phrases and 9 slipped through, because the first version
# pinned topic words ("DONE", "visibility") and not the sentences that carry the obligation. Every
# rule below is pinned by its own exact phrase, and the owner's wording is pinned LINE BY LINE.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
REF="$REPO_ROOT/skills/_shared/domain-specs.md"
PROMPT="$REPO_ROOT/skills/_shared/domain-spec-writer-prompt.md"

fail() { echo "FAIL: $*" >&2; exit 1; }
note() { echo "  ok — $*"; }

# near <file> <anchor regex> <partner regex> [window] — whole-file proximity, case-insensitive.
# grep matches one line at a time and a wrapped sentence splits the pair, so this is Python.
near() {
    python3 - "$1" "$2" "$3" "${4:-300}" <<'PYNEAR'
import re, sys
text = open(sys.argv[1], encoding="utf-8").read().lower()
anchor, partner, win = sys.argv[2].lower(), sys.argv[3].lower(), int(sys.argv[4])
ok = any(re.search(partner, text[max(0, m.start() - win):m.end() + win])
         for m in re.finditer(anchor, text))
sys.exit(0 if ok else 1)
PYNEAR
}

[ -f "$REF" ] || fail "skills/_shared/domain-specs.md missing"
[ -f "$PROMPT" ] || fail "skills/_shared/domain-spec-writer-prompt.md missing"

# Whitespace-normalised copies: a wrapped phrase must still match as one string.
NORM="$(mktemp)"; NORMP="$(mktemp)"; OWNER="$(mktemp)"
trap 'rm -f "$NORM" "$NORMP" "$OWNER"' EXIT
tr '\n' ' ' < "$REF" | tr -s ' \t' ' ' > "$NORM"
tr '\n' ' ' < "$PROMPT" | tr -s ' \t' ' ' > "$NORMP"

# Exact phrase, case-SENSITIVE: a mutation that flips "never" to "always" must not pass.
has()  { grep -qF -- "$1" "$NORM"  || fail "domain-specs.md does not carry: $1"; }
hasp() { grep -qF -- "$1" "$NORMP" || fail "domain-spec-writer-prompt.md does not carry: $1"; }

echo "test-domain-specs: verified-case shape..."
for f in 'rule: RULE-<n>' '| lane: web|android|ios' '| start: <url or screen>' '| role: <role>' \
         '| auth: <env var or fixture name>' '| data: <preconditions and seed data>' \
         '| steps: <ordered list, each with the locator actually used>' \
         "| expect: <the rule's expected value, observed>" '| evidence: <screenshot path>'; do has "$f"; done
has 'Never a literal password, token or other credential'
has 'is never passed to the writer'
note "all nine fields present in order, auth carries no literal credential"

echo "test-domain-specs: locations and tag..."
has 'tests/e2e/domain/<rule-id-lowercase>.spec.ts'
has '.maestro/domain/<rule-id-lowercase>.yaml'
has '@RULE-<n>'
note "both locations and the @RULE- title tag present"

echo "test-domain-specs: assertion rule..."
has "Each test asserts the rule's **expected value**"
has 'a visibility-only assertion is **refused**'
hasp 'Assert the `expect:` value exactly.'
hasp 'A visibility-only assertion is refused'
note "expected-value rule and visibility refusal pinned in both files"

echo "test-domain-specs: runner rules and the one browser..."
has '`workers: 1`, `retries: 0`, headed'
has 'reused through `connectOverCDP`; never closed and reopened per test'
has 'The writer runs all its new files in one command, never one run per file'
has 'max 2 runs in total'
has "A third run needs the owner's permission"
has 'Maestro:** runs one flow at a time'
has 'launches Chrome ONCE, with `--remote-debugging-port=9222`'
has '`PW_CDP_ENDPOINT`; default `http://127.0.0.1:9222`'
has '`tests/e2e/domain/fixtures/cdp.ts`'
has "chromium.connectOverCDP(process.env.PW_CDP_ENDPOINT ?? 'http://127.0.0.1:9222')"
has 'never closes them'
has 'BLOCKED: no CDP browser at <endpoint>'
has 'It does not start a browser of its own'
note "runner rules, one-command rule and CDP fixture pinned"

echo "test-domain-specs: runner absent..."
has '`@playwright/test` is a dependency in the project'"'"'s `package.json`'
has '`maestro` is on PATH, and a device or emulator is connected'
has 'ask with `AskUserQuestion` whether to add it'
has 'The writer never installs a runner on its own'
has 'A missing runner is offered, not assumed'
has 'domain-specs: not written — <reason>'
has 'The reason is never empty'
has 'domain-specs: not written — no device'
note "runner-absent offer, never-install rule and both not-written lines pinned"

echo "test-domain-specs: a changed expected value is a business bug..."
has 'the failure is a **business bug** until the owner approves a change to the rule'
has 'is "healed" silently and is forbidden'
has 'recorded in `docs/qa/DOMAIN.md` first'
note "healing rule pinned"

echo "test-domain-specs: ledger lines and the pre-run..."
has 'domain-specs: written — <n> file(s) @ <sha>'
has 'domain-prerun: not applicable — no domain specs'
has 'npx playwright test --grep @RULE- --workers=1 --retries=0 --headed'
has 'maestro test .maestro/domain/'
has 'Each lane runs only when its folder holds files'
has 'only when `tests/e2e/domain/` holds at least one `*.spec.ts` file'
has 'only when `.maestro/domain/` holds at least one `*.yaml` file'
has 'never BLOCKING and never counted as a pass'
has 'senior-qa: BLOCKING @ <sha> — regression <ids>'
has 'is held until the refuters have ruled, then recorded in the single final line'
has 'when a finding survived too the line is `regression <ids>; <finding ids>`'
note "pre-run is conditional per lane; empty folder is not applicable, never BLOCKING"

echo "test-domain-specs: writer prompt rules..."
head -n1 "$PROMPT" | grep -qxF 'model-tier: exec' \
    || fail "the writer prompt's FIRST line is not exactly 'model-tier: exec'"
hasp 'Dispatch ONE `general-purpose` subagent with `model: "sonnet"`'
hasp 'Do not invent a locator.'
hasp 'Never write a literal password or credential into a file.'
hasp 'Recreate the `data:` preconditions before the steps.'
hasp 'Write only those files and the fixture.'
hasp 'This role never edits application code, configuration or any other test.'
hasp 'Run all new files in ONE command, never one run per file'
hasp 'npx playwright test tests/e2e/domain/<new files> --workers=1 --retries=0 --headed'
hasp 'At most 2 runs in total.'
hasp 'Every file must pass before you report.'
hasp '`DONE: <file paths>` followed by the run output'
hasp '`BLOCKED: <verbatim failure>`'
hasp 'BLOCKED: no CDP browser at <endpoint>'
hasp 'You do not start a browser.'
hasp "chromium.connectOverCDP(process.env.PW_CDP_ENDPOINT ?? 'http://127.0.0.1:9222')"
hasp 'reuses the existing context and page, and never closes them'
note "writer prompt is exec tier and every rule sentence is pinned"

echo "test-domain-specs: the owner's wording, line by line..."
# The owner's own words, copied from his standing rules. The prompt must contain every line
# EXACTLY: a paraphrase loses content ("kecil di pojok layar", "frameLocator", the 60-second
# timeout rule), and a mutated line must fail here by name.
cat > "$OWNER" <<'OWNERRULES'
- **Headed, bukan headless.** Ali menonton. Headless ditolak, juga untuk debug/ulang uji.
- **Satu jendela browser untuk seluruh sesi.** Dibuka SEKALI, kecil di pojok layar, dan TIDAK PERNAH ditutup lalu dibuka lagi — tidak per tes, tidak per spec, tidak saat tes gagal, tidak saat ulang uji.
- Cara: Chrome dijalankan sekali dengan `--remote-debugging-port`; spec tersambung lewat `connectOverCDP` dan memakai ulang context + page yang sama (fixture worker-scoped). Jangan `browser.newContext()` / `close()`. Atau pakai Playwright MCP (satu jendela tetap).
- Semua spec dalam satu perintah, `workers: 1`, `retries: 0`.
- Jangan buka `show-report` atau aplikasi lain.
- Tes gagal = BERHENTI menjalankan, cari penyebabnya dulu (baca error, DOM, kode komponen), baru perbaiki. Dilarang menebak-ganti locator lalu jalankan lagi.
- **Maksimum 2 kali menjalankan uji.** Jalan pertama, lalu paling banyak SATU kali ulang sesudah penyebabnya ditemukan dan diperbaiki. Masih gagal = BERHENTI, tandai langkah itu "TIDAK TERUJI + sebab", laporkan apa adanya. Jalan ketiga hanya dengan izin Ali.
- Saat memperbaiki satu langkah, jalankan langkah itu saja (`-g` / tes terpisah). Jangan ulang langkah yang sudah lulus. Putaran penuh hanya SATU kali di akhir.
- Jangan pakai timeout panjang (60 detik) untuk menunggu teks; tunggu elemen yang pasti ada.
- Isi panel layar belah, modal tertanam, dan sejenisnya = iframe: cari lewat `frameLocator`, bukan halaman utama.
- **Maksimum 4 worker per perintah uji**, di semua proyek. Playwright tetap `workers: 1`.
- **Jangan jalankan uji penuh, lint penuh, typecheck, dan build bersamaan.** Satu perintah berat pada satu waktu, berurutan.
- **Sesi atau agen lain sedang menjalankan uji?** Cek dulu (`rtk proxy ps -axo rss,args | grep -E 'jest|vitest'`). Kalau ada, tunggu selesai atau jalankan hanya berkas uji yang disentuh, bukan putaran penuh.
- Proses uji yang tertinggal (watch mode, worker yatim) dimatikan sebelum sesi selesai.
OWNERRULES
n_owner=0
while IFS= read -r line; do
    [ -n "$line" ] || continue
    n_owner=$((n_owner + 1))
    grep -qxF -- "$line" "$PROMPT" || fail "owner rule line missing or altered in the writer prompt: ${line:0:70}..."
done < "$OWNER"
[ "$n_owner" -eq 14 ] || fail "expected 14 owner rule lines, read $n_owner — the heredoc in this test changed"
note "all $n_owner owner rule lines present verbatim"

echo "test-domain-specs: the proximity helper's own positive control..."
near "$NORM" 'visibility' 'definitely-not-in-this-file-xyzzy' \
    && fail "near() matched a string that is not in the file — every assertion using it is vacuous"
echo "  ok — near() can fail"
near "$NORM" 'visibility' 'refused' \
    || fail "near() cannot succeed on a pair that is in the file"
echo "  ok — near() can succeed"

echo "test-domain-specs: PASS"
