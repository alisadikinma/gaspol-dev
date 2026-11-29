# Domain Specs — permanent, rule-tagged tests for business rules

Read by the Senior QA protocol (`gaspol-verify`, Phase D) after it has driven the running app and
checked a business rule from `docs/qa/DOMAIN.md`. Each case it verified becomes a permanent test that
re-checks the same rule on every later ticket. The format of `DOMAIN.md` and its rule ids
(`RULE-<n>`, `FLOW-<n>`) are defined in [domain-file.md](domain-file.md); this file does not restate them.

**The text lives here and only here.** The protocol and the writer prompt reference this file; they
do not copy its rules.

## 1. The verified case

Phase D emits one verified case per rule it checked live, in exactly this shape. The writer reads
nothing else, so a field left out is a field the test cannot be written from.

```text
rule: RULE-<n> | lane: web|android|ios | start: <url or screen> | role: <role> | steps: <ordered list, each with the locator actually used> | expect: <the rule's expected value, observed> | evidence: <screenshot path>
```

| Field | Meaning |
|-------|---------|
| `rule:` | the `RULE-<n>` id from `DOMAIN.md` the case proves |
| `lane:` | `web` (Playwright), `android` or `ios` (Maestro) |
| `start:` | the URL or screen the steps begin from |
| `role:` | the role the session ran as; the test logs in as that role |
| `steps:` | ordered, one action each, **with the locator actually used** when the case was driven. A step with no locator is a step the writer has to guess |
| `expect:` | the rule's expected value **as observed on screen**, for example `Rp 1.250.000`, not "a total appears" |
| `evidence:` | path of the screenshot taken at the moment `expect:` was observed |

A case whose `expect:` was not observed is not a verified case and is never passed to the writer.

## 2. Where the tests live

| Lane | Path |
|------|------|
| web | `tests/e2e/domain/<rule-id-lowercase>.spec.ts` |
| android, ios | `.maestro/domain/<rule-id-lowercase>.yaml` |

`<rule-id-lowercase>` is the rule id in lowercase: `RULE-12` becomes `rule-12`. One file per rule.

The test title carries the rule id as a tag: `@RULE-<n>`. That tag is the whole link between a test
and the business rule: it is what the pre-run greps for (section 7) and what `domain-lint --coverage`
reads.

## 3. What a test asserts

Each test asserts the rule's **expected value**: the number, the status, the text or the state the
rule defines. An assertion that only checks that an element is visible, present or enabled passes
while the rule is broken, so a visibility-only assertion is **refused**: the writer returns `BLOCKED`
for that case instead of writing it, and says which `expect:` carried no value.

## 4. Runner rules

- **Playwright:** `workers: 1`, `retries: 0`, headed. One browser window for the whole run, opened
  once and reused through `connectOverCDP`; never closed and reopened per test.
- **max 2 runs** per file. The first run may fail; the second happens only after the cause is
  found and fixed. Still red after the second run: stop, mark the case `BLOCKED` with the failure
  verbatim. A third run needs the owner's permission.
- **Maestro:** runs one flow at a time, never in parallel.

## 5. Runner absent

The writer never installs a runner on its own. Before writing anything, check:

- web lane: `@playwright/test` is a dependency in the project's `package.json`
- android or ios lane: `maestro` is on PATH

A missing runner is offered, not assumed: ask with `AskUserQuestion` whether to add it (options
include declining). Declined, or the add fails: write no file for that lane and record
`domain-specs: not written — <reason>`. The reason is never empty. The Senior QA verdict does not
change: the rules were still verified live; only the permanent tests are missing.

## 6. A changed expected value is a business bug

A test's expected value comes from the business rule, not from what the app happens to print today.
When a later change makes a domain spec fail, the failure is a **business bug** until the owner
approves a change to the rule. Editing the `expect` value, loosening the assertion or deleting the
test so it passes is "healed" silently and is forbidden. The only legitimate edit to an expected value
is one the owner approved, recorded in `docs/qa/DOMAIN.md` first.

## 7. Ledger lines and the pre-run

Two ledger lines, one per ticket, written by the protocol after the writer reports:

```text
domain-specs: written — <n> file(s) @ <sha>
domain-specs: not written — <reason>
```

The deterministic pre-run happens at the start of the next Senior QA pass, before any exploration, so
a regression is found by a command and not by a model's judgement:

```text
npx playwright test --grep @RULE- --workers=1
maestro test .maestro/domain/
```

A red result is recorded `senior-qa: BLOCKING @ <sha> — regression <ids>`, where `<ids>` lists the
`RULE-<n>` tags that failed. It blocks the ticket the same way a failing suite does; see section 6
for what may and may not be done about it.
