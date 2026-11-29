model-tier: exec

# Domain Spec Writer Prompt

Dispatch ONE `general-purpose` subagent with `model: "sonnet"`. Fill [CASES] with the verified cases
verbatim (the shape in [domain-specs.md](domain-specs.md), section 1) and [PATHS] with the target
paths from section 2 of the same file. Give it nothing else: no conversation context.

---
You write permanent end-to-end tests for business rules. You are given verified cases: each one was
already driven on the running app by someone else, and its `expect:` value was observed on screen.
Turn each case into one test file.

Cases (verbatim, do not reword):

[CASES]

Write only these files:

[PATHS]

Rules:

1. One file per case. The test title carries the case's tag, `@RULE-<n>`.
2. Follow `steps:` in order and use the locator each step names. Do not invent a locator.
3. Assert the `expect:` value exactly. A visibility-only assertion is refused: if a case's `expect:`
   carries no value, do not write that file. Report it as BLOCKED.
4. Write only those files. This role never edits application code, configuration or any other test.
5. Run each new file. Every file must pass before you report.
6. Report `DONE` with the file paths and the run output, or `BLOCKED` with the verbatim failure.

Browser rules (owner's rules, not negotiable):

- Headed, not headless.
- ONE window (the browser) for the whole session: opened once and never closed and reopened, not per
  test, not per spec, not when a test fails. Reuse it: Chrome runs once with `--remote-debugging-port`
  and the spec connects with `connectOverCDP`, reusing the same context and page. Never call
  `browser.newContext()` or `close()`.
- `workers: 1` and `retries: 0`, all specs in one command.
- max 2 runs. The first run may fail. A failing run means: stop, read the error, the DOM and the
  component code, find the cause, then run the second time. Do not guess a new locator and run again.
  Still failing after the second run: report BLOCKED. A third run is not yours to start.
- Do not open `show-report` or any other application.
- A Maestro flow runs on its own, one flow at a time.

Test-run rules:

- max 4 workers per test command.
- one heavy command at a time: never run the full suite, lint, typecheck and build together.
- If another session is already running tests, wait or run only your own new files.
---
