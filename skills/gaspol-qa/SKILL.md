---
name: gaspol-qa
description: "Use when you want the Senior QA to check business flow, domain rules and UI/UX of the running app — standalone, or invoked by gaspol-finish Step 2b."
---

# gaspol-qa — the Senior QA, callable on its own

The Senior QA judges the running app against the project's approved `docs/qa/DOMAIN.md` and against
consistency oracles. This skill is the whole orchestration around that judgement: lint, app start,
the shared browser window, the domain pre-run, the dispatch, the refuters, the test writer and the
ledger lines. `gaspol-finish` Step 2b invokes this skill and acts on the `senior-qa:` line it
leaves; the same flow runs when you call it directly. It exists once, here.

The agent's rules, the finding format, the classes and the ledger states are in
[skills/_shared/senior-qa.md](../_shared/senior-qa.md) and `agents/senior-qa.md`. This skill points
at them and does not restate them.

## Inputs

- `BASE`: the commit the branch started from. `gaspol-finish` passes it. Run standalone, take
  `git merge-base HEAD <default branch>`.
- `TICKET`: the ticket id of the branch, which names the ledger `.gaspol/progress/PROGRESS-<TICKET>.md`.
  No ticket on the branch means no ledger; see Step 9.
- The spec path: the `**Spec:**` line of the plan header. A branch with no spec passes
  `none — no spec on this branch` and never a guessed path.

## The Steps

### Step 1: Lint DOMAIN.md and find the lane

```bash
: "${CLAUDE_PLUGIN_ROOT:?CLAUDE_PLUGIN_ROOT is unset}"
rc=0
LINT="$("$CLAUDE_PLUGIN_ROOT/skills/gaspol-verify/scripts/domain-lint" docs/qa/DOMAIN.md)" || rc=$?
LANE="$("$CLAUDE_PLUGIN_ROOT/skills/gaspol-execute/scripts/detect-app-target" .)"
```

Keep `LINT` (its line goes to the agent verbatim), its exit code, and `LANE` (the lane lines with
their readiness probes). The `: "${CLAUDE_PLUGIN_ROOT:?…}"` line stops loudly when the variable is
unset. It sits on its own line because inside `$(...)` an unset variable would read as a lint failure
and send you to fix DOMAIN.md. A relative path would run whatever script the target project ships at
that path.

### Step 2: Is there anything to check

No user-visible or business behaviour changed in `BASE..HEAD` (docs, config, a skills repository, a
refactor with no observable change): record `senior-qa: N/A — <reason>` and stop.

Behaviour changed but `detect-app-target` printed nothing: record
`senior-qa: not run — no app surface` and stop. A lane line `<lane>: UNKNOWN — <tool> not installed`
means STOP and ask; a missing tool is neither a pass nor an absent device
(`skills/_shared/live-app-check.md` states the adb outcomes).

### Step 3: The DOMAIN.md gate

Read the exit code from Step 1.

- exit 0 with `status: approved`: continue.
- exit 0 with `status: draft`: record `senior-qa: not run — DOMAIN.md not approved` and stop. A draft
  never blocks and is never a pass; dispatching on it would produce only advisory findings.
- exit 4 means DOMAIN.md is absent, which is an older project. Offer the one-time creation with one
  `AskUserQuestion` (create now, or decline); its procedure is in
  [skills/_shared/domain-file.md](../_shared/domain-file.md). Created and approved by the owner: run
  Step 1 again. Declined, with the owner's reason: record
  `senior-qa: not run — DOMAIN.md absent, creation declined: <reason>` and stop. A decline with no
  reason is asked again.
- exit 1 is BLOCKING: fix DOMAIN.md, then run Step 1 again. Show the lint lines.
- exit 3 is UNKNOWN: STOP and ask. Never read an unreadable contract as an empty one.

### Step 4: Start the app, open the one window, run the pre-run

1. Start the app with the lane's start command and wait by condition, as
   `skills/_shared/live-app-check.md` says. A mobile lane follows the adb states in
   that file and the mobile rule in `skills/_shared/senior-qa.md` section 7.
2. Launch Chrome ONCE, as a small window in a corner of the screen, with `--remote-debugging-port=9222`.
   If something already answers on that port, reuse it. Wait for `/json/version` by condition.

   ```bash
   CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
   [ -x "$CHROME" ] || CHROME="$(command -v google-chrome || command -v chromium || true)"
   curl -sf http://127.0.0.1:9222/json/version >/dev/null || [ -z "$CHROME" ] || \
     "$CHROME" --remote-debugging-port=9222 --user-data-dir=".gaspol/qa/<TICKET>/chrome-profile" \
       --window-size=480,720 --window-position=0,0 about:blank &
   ```

   Nothing answers on the port and neither the macOS path, `google-chrome` nor `chromium` exists:
   record `senior-qa: not run — no Chrome found` and stop.

3. Domain tests reach this window through `PW_CDP_ENDPOINT` (default `http://127.0.0.1:9222`). The
   Playwright MCP must be attached to the same browser: its `--cdp-endpoint` option, or the
   environment variable `PLAYWRIGHT_MCP_CDP_ENDPOINT`
   ([README](https://github.com/microsoft/playwright-mcp)). An unattached MCP launches its own
   browser on its first `browser_navigate`, so the check starts without navigating. Check the MCP
   config first, without navigating: run `claude mcp get playwright` and look for `--cdp-endpoint` or
   `PLAYWRIGHT_MCP_CDP_ENDPOINT` pointing at the shared endpoint. Only when that shows it attached,
   confirm it: navigate the MCP to `about:blank#gaspol-qa-<TICKET>` and look for that URL in
   `curl -s http://127.0.0.1:9222/json/list`. Never navigate before the config check shows the MCP
   attached. This attach check has not been run against a live Playwright MCP; treat a failed check as not attached.
4. Not attached, or `claude mcp get` fails: fall back to Claude in Chrome when its tools
   (`mcp__claude-in-chrome__*`, possibly deferred: load them with one ToolSearch) are available.
   Open ONE tab with `tabs_context_mcp` (`createIfEmpty: true`); that tab is the shared window for
   the whole run. Pass `browser: claude-in-chrome, tab <id>` to the agent with the other inputs and
   record `browser: claude-in-chrome — Playwright MCP not attached`. The domain pre-run and the
   test writer still use `PW_CDP_ENDPOINT`; Claude in Chrome replaces only the MCP.
   Neither is available: before any `browser_navigate`, ask ONE `AskUserQuestion`
   with these options, and act on the answer. Never open a second window silently.
   - `[Show the setup command and stop]`: print the MCP setup with `--cdp-endpoint http://127.0.0.1:9222`,
     record `senior-qa: not run — Playwright MCP not attached to the shared browser` and stop.
   - `[Allow a second window for this run]`: the MCP may open its own window for this run only.
   - `[Skip domain tests — record `domain-specs: not run — no shared browser`]`: run no pre-run and no
     writer, and do not dispatch the agent on the web lane; record `senior-qa: not run — no shared browser`.
5. Never close the window. It lives for the whole session and is never reopened.
6. Run the domain pre-run BEFORE the Senior QA dispatch. Follow section 7 of
   [skills/_shared/domain-specs.md](../_shared/domain-specs.md). Each lane runs only when its folder
   holds files:

   ```bash
   PW_CDP_ENDPOINT="${PW_CDP_ENDPOINT:-http://127.0.0.1:9222}" npx playwright test --grep @RULE- --workers=1 --retries=0 --headed
   maestro test .maestro/domain/
   ```

   The web command runs only when `tests/e2e/domain/` holds at least one `*.spec.ts` file. The
   Maestro command runs only when `.maestro/domain/` holds at least one `*.yaml` file.

   Neither folder holds a spec: record `domain-prerun: not applicable — no domain specs`; that is not
   a pass. A lane that ran red: note the `RULE-<n>` tags that failed. Hold the red pre-run result until
   after the refuters; do not write a ledger line for it yet, because Step 6 writes the one final line.
   Red is a verdict, not a stop: continue to Step 5 and pass the failed ids as the pre-run result.

### Step 5: Dispatch the Senior QA

Count the run first, from inside `gaspol-finish` and standalone alike. With no ticket, use the
branch name with `/` replaced by `-`.

```bash
: "${CLAUDE_PLUGIN_ROOT:?CLAUDE_PLUGIN_ROOT is unset}"
"$CLAUDE_PLUGIN_ROOT/skills/gaspol-finish/scripts/gate-budget" spend <TICKET> senior-qa
```

Exit 1: do not dispatch. Use the recorded `senior-qa:` line, or record
`senior-qa: not run — budget used`. Exit 3: STOP and ask. When the owner invokes `gaspol-qa`
directly and the budget is used, that request is the approval: pass
`--owner "owner invoked gaspol-qa"`. A call from `gaspol-finish` never does.

Dispatch `gaspol-dev:senior-qa` with `model: "opus"` (`model-tier: judge`):

```text
Agent(subagent_type: "gaspol-dev:senior-qa", model: "opus")   # model-tier: judge
```

Pass exactly the inputs section 1 of `skills/_shared/senior-qa.md` lists, and nothing else: the
`DOMAIN.md` path with its `LINT` line, the spec path, `BASE..HEAD`, the lane line, the app URL, the
pre-run result, the ticket id and the note that the headed window is open. The evidence folder is
`.gaspol/qa/<TICKET>/`, which is gitignored; with no ticket use `.gaspol/qa/adhoc/`.

The agent returns a provisional verdict line, findings, proposals and verified cases.

### Step 6: Refute each BUSINESS and UX-4 finding

Refutation is done here, by this skill: a subagent cannot dispatch subagents. For each finding the
agent returned, dispatch one refuter per finding marked `needs refutation`, the pattern of
`gaspol-review` Step 2.5:

```text
Agent(subagent_type: "general-purpose", model: "opus")   # model-tier: judge
```

Dispatch each with `model: "opus"` and write `model-tier: judge` beside it at the call site. Give it the
finding, the `DOMAIN.md` rule the finding cites and the finding's steps, tell it to try to prove the
finding wrong, and bind it to the Hard limits of `skills/_shared/senior-qa.md` and the one open
window. The rule is section 6 of that file. Default to REFUTED; an unverifiable finding is kept.

Refuters run one at a time, because they share the one browser window.

The agent's verdict line is provisional. Write the final `senior-qa:` line only after every refuter
has ruled. A BUSINESS finding or a UX-4 finding that survives blocks. Write ONE final line:

- Pre-run red and a finding survived: `senior-qa: BLOCKING @ <sha> — regression RULE-3; RULE-12, UX-checkout-1`.
  The regression ids come before the `;` and the surviving finding ids after it.
- Pre-run red only: `senior-qa: BLOCKING @ <sha> — regression <ids>`.
- A finding survived, pre-run not red: `senior-qa: BLOCKING @ <sha> — <ids>`, where `<ids>` are the
  rule ids and any `UX-<screen>-<n>` ids.
- Neither: the run passed.

The refuter also rules whether the defect exists at `BASE`. `PRE-EXISTING`, with the unchanged code
quoted as proof, never blocks: append it to `## Utang terbuka` and tell the owner as
`skills/_shared/fix-loop.md` says. No proof means it is not pre-existing.

`CONFLICT`, `ORACLE-<kind>`, `PROPOSED`, UX-3 and UX 0 to 2 never block.

BLOCKING sends the ticket back to fixing, bounded by `skills/_shared/fix-loop.md`; the cap is not
repeated here.

### Step 7: On a pass, write the permanent tests

Only a pass leads here. Take the agent's verified cases and dispatch the writer exactly as
`skills/_shared/domain-spec-writer-prompt.md` says, with the paths from section 2 of `domain-specs.md`
and `PW_CDP_ENDPOINT`. A missing runner is offered, never installed (section 5 of `domain-specs.md`).

The writer reports `DONE: <paths>` or `BLOCKED: <reason>`. Commit only the files the writer reports.
Use `git add` by exact path, never `git add .`; the commit changes no application code. Take `<sha>`
from `git rev-parse HEAD` after that commit. Record:

- `domain-specs: written — <n> file(s) @ <sha>`, or `domain-specs: not written — <reason>` with a
  reason that is never empty.
- `rule-coverage:` from the lint, over the test directories that exist:

  ```bash
  : "${CLAUDE_PLUGIN_ROOT:?CLAUDE_PLUGIN_ROOT is unset}"   # each bash block is a fresh shell
  DIRS=""; for d in tests/e2e/domain .maestro/domain; do [ -d "$d" ] && DIRS="$DIRS $d"; done
  [ -z "$DIRS" ] || "$CLAUDE_PLUGIN_ROOT/skills/gaspol-verify/scripts/domain-lint" --coverage docs/qa/DOMAIN.md $DIRS
  ```

  Build the list from the directories that exist; a missing directory makes the lint exit 3. None
  exist: no figure is computed; record `rule-coverage: n/a — no domain test dirs`. Coverage is
  informational and never blocks.

### Step 8: The owner's decisions

Open one `AskUserQuestion` for each `RULE-NEW-<n>` approval and one for each `CONFLICT` ruling. Never
batch them: each is a separate decision and the owner may answer them differently.

- `RULE-NEW-<n>` approved: add it to `docs/qa/DOMAIN.md` with its label (the Update procedure in
  `domain-file.md`), run `domain-lint`, and commit that one file. An approved rule blocks from the next
  ticket on, never retroactively.
- `CONFLICT`: show both texts and let the owner rule. The fix loop never overrules an approved rule.
- UX severity 3 is appended to `## Utang terbuka` with its screenshot path.
- UX severity 0 to 2 is listed in the report only.

### Step 9: Record the result

The lines go in the ledger above `## Log`, as `skills/_shared/senior-qa.md` section 9 defines them.
The reason is mandatory and an empty one is refused. When nothing blocked, the final line is:

```text
senior-qa: PASS @ <sha>
```

`<sha>` is `git rev-parse HEAD` taken after the last commit of this run. Otherwise the final line is
the BLOCKING, `not run` or `N/A` line from the steps above. `PASS @ <sha>` is reused only under the
rule in that section.

Standalone, the same lines are recorded. No ledger (no ticket): print the result and record nothing.
That covers every ledger line and the `## Utang terbuka` append, and no ledger is invented for it.
This skill never merges, never pushes and never closes the browser. The only commits it makes are the writer's test files and an approved `DOMAIN.md` rule.

### Step 10: After a fix, check only what failed

The failed ids are every id on both sides of the `;` in the BLOCKING line. The `<ids>` list mixes
`RULE-<n>`, `FLOW-<n>` and `UX-<screen>-<n>`; never assume every id is a RULE. After the fix, the
orchestrator repeats each failed id's own steps **once** in the open window, and runs only the
domain tests tagged with a failed RULE. Never dispatch the agent again, and never a new refuter. A new problem seen
on the way is recorded in `## Utang terbuka`; it does not block.

Every failed id is closed: record `senior-qa: PASS @ <sha> — rechecked <ids>`. One is still open:
keep the BLOCKING line and follow `skills/_shared/fix-loop.md`, which holds the round cap. The
check could not run (for example, the browser closed): record
`senior-qa: not run — recheck of <ids>: <reason>`, never a pass; the ids stay open.
