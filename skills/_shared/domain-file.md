# The DOMAIN.md Contract — shared by `gaspol-brainstorm`, `gaspol-plan` and `gaspol-finish`

Senior QA judges a ticket against what is correct for the project's **domain**. That needs a
written contract. This file states the contract's format and how it is drafted and kept current,
once. A caller references it and never restates it.

## Location

`docs/qa/DOMAIN.md` in the **target project**, committed in that project's repo. One file per
project.

## Status line

The file carries exactly one status line:

```text
status: draft
status: approved — YYYY-MM-DD
```

A `status: draft` file never produces a BLOCKING finding. Until the owner approves, no rule in the
file may block anything. `domain-lint` (`skills/gaspol-verify/scripts/domain-lint`) reads the line.

## Sections

1. **Business flows** — numbered steps, each with an id `FLOW-<n>`.
2. **Roles and permissions** — a role × action table.
3. **States and transitions** — allowed transitions AND explicitly forbidden ones.
4. **Calculation and limit rules** — money, stock, dates, input bounds.
5. **Domain UX standards** — for example touch targets of at least 44px.

## Rule line

Every rule and flow is one list line:

```text
- **RULE-<n>** <text> [<label>]
- **FLOW-<n>** <text> [<label>]
```

Exactly one label per line, one of:

| Label | Meaning |
|---|---|
| `[industry: <url>]` | from industry practice; `<url>` is an http(s) URL |
| `[project: <path>]` | from the project's own spec or code; `<path>` is a file |
| `[owner]` | the owner's decision |
| `[owner: <note>]` | the owner's decision with its reason or a vault note |

A rule with no label, or two labels, is invalid. Ids are unique. `domain-lint` skips fenced
blocks, and a file with zero rules is BLOCKING.

## When it is created and updated

- **Created once**, when the project is first built: `gaspol-brainstorm` Phase 0, architectural
  path, when `docs/qa/DOMAIN.md` is absent. Research takes about 20 minutes; at the start of a
  ticket that is acceptable.
- **Updated** only when a feature changes the business flow.
- At finish, an absent file means an older project: `gaspol-finish` offers the one-time creation.

## Draft procedure

1. Invoke `gaspol-research` with the project's domain as topic. Firecrawl finds and reads the
   sources; `notebooklm ask` synthesises them with citations. A missing or unauthenticated tool is
   `research-tools: UNKNOWN` → STOP and ask the owner. Never fall back to another search tool.
2. Merge the result with the spec, the project CLAUDE.md, the code (routes, guards, validators,
   status enums) and the vault playbook for the domain when it resolves. A vault note is labelled
   `[owner: <vault note>]`. An absent vault is not a failure.
3. Industry practice contradicts the project's spec or code: ask the owner with `AskUserQuestion`.
   The project's decision wins. Write the rule `[owner]` and record the reason.
4. The owner approves through `AskUserQuestion`. Only then write `status: approved — <date>`.
5. Run `domain-lint` on the file.

**Security rail.** NotebookLM is an external service. Only public URLs reach it. The project's
spec, code, DOMAIN.md and any client data are never uploaded.

## Update procedure

Each Senior QA run lists new behaviour in the diff that no rule covers and **proposes** rules as
`RULE-NEW-<n>`. The owner approves each through `AskUserQuestion`. An approved rule blocks from the
**next** ticket on, never retroactively on the ticket that proposed it.

## Conflict with a later spec

An approved rule that contradicts a later spec is a `CONFLICT` finding, never BLOCKING. The owner
rules. The fix loop (`skills/_shared/fix-loop.md`) may not overrule an approved DOMAIN.md rule.

## Shift-left: `## Domain rules touched`

`gaspol-brainstorm` Phase 6 writes this section into the spec. One row per rule id: the id, the
rule text, and 2–4 example cases written `given / when / then`:

```text
## Domain rules touched

| Id | Rule | Cases (given / when / then) |
|---|---|---|
| RULE-02 | A return needs the original receipt | given a sale / when return without receipt / then refused |
```

`gaspol-plan` copies each row into the Verification block of the phase that implements it, as
`- [ ] RULE-<n>: <then>`.

## Worked example

```text
# Domain — multi-branch POS
status: approved — 2026-11-29

## Business flows
- **FLOW-01** Cashier opens a shift, sells, closes the shift with a cash count. [project: docs/plans/pos-spec.md]

## Roles and permissions
| Role | Sell | Refund | Discount over 20% |
|---|---|---|---|
| Cashier | yes | with receipt | no |
| Supervisor | yes | yes | yes |

## States and transitions
- **RULE-01** An order moves draft → submitted → approved. approved without submitted is forbidden. [owner: owner decision, approvals need two steps]

## Calculation and limit rules
- **RULE-02** A refund never exceeds the amount paid on the original sale. [industry: https://example.org/pos-refund-practice]

## Domain UX standards
- **RULE-03** Touch targets on the cashier screen are at least 44px. [industry: https://example.org/touch-target-guidance]
```
