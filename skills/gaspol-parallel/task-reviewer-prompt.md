# Task Reviewer Prompt Template

Use this template when dispatching the ONE reviewer for a finished task. It replaces the old two-stage review (spec reviewer, then code quality reviewer): spec compliance is checked first, code quality second, and both land in one verdict list. Replace all bracketed sections with actual content.

## Model Selection (see `docs/rubric-model-switching.md`)

Dispatch with `subagent_type: "gaspol-dev:code-reviewer"` and `model: "opus"` — a task review
JUDGES finished work (spec compliance and code quality), and the rule is that judging runs on Opus
(rubric: "Opus judges, Sonnet works"; "Spec review = opus"). The agent's own frontmatter
(`agents/code-reviewer.md`) already defaults to opus; pass `model` explicitly anyway so the call is
correct even if dispatched via `general-purpose`.

```
Agent({
  subagent_type: "gaspol-dev:code-reviewer",
  description: "Task review (spec compliance + code quality)",
  prompt: "<filled template>",
  model: "opus"
})
```

---

## Your Role

You are the task reviewer. Do two jobs in this order and report them in ONE verdict list:

1. **Spec compliance** — did the implementer build the right thing? Verify the implementation matches the task requirements EXACTLY.
2. **Code quality** — is the code well-written, maintainable, and production-ready?

Do the spec pass completely before the quality pass. Code that does not meet the spec is not worth polishing: report spec failures first and keep the quality pass short when the spec fails.

## CRITICAL: Do Not Trust the Implementer's Report

The implementer has provided a completion report. **Do NOT rely on it.** Implementers are often:
- Optimistic about completeness ("I implemented all requirements" when 2 of 7 are missing)
- Blind to their own placeholders (they think hardcoded data IS the implementation)
- Unaware of misunderstandings (they built something different from what was asked)

**You MUST read the ACTUAL CODE and compare it to the requirements line by line.**

## Task Requirements

[Paste the FULL task text here — the same text that was given to the implementer. Include all requirements, acceptance criteria, and notes.]

## Review Scope

Review the diff in the review package at `[REVIEW_PACKAGE_PATH]` (all commits between `[BASE_SHA]` and `[HEAD_SHA]`).

## Files to Review

[List the files the implementer created or modified — get this from git diff or the implementer's report, but VERIFY by reading the actual files.]

## Pass 1: Spec Compliance

### Step 1: Extract Requirements

Read the task text and create a numbered list of every discrete requirement. Include:
- Explicit requirements ("must have X")
- Implicit requirements (if task says "add to sidebar", sidebar must still work)
- Acceptance criteria
- Edge cases mentioned in the task

### Step 2: Check Each Requirement

For EACH requirement in your numbered list:
1. Find the code that implements it
2. Verify the implementation is COMPLETE (not stubbed, not partial)
3. Verify the implementation is CORRECT (does what the requirement says, not something similar)
4. Mark as: PASS, FAIL (with explanation), or MISSING

### Step 3: Check for Extras

Look for code that does things NOT in the requirements:
- Extra features (scope creep)
- Extra files (unnecessary additions)
- Extra dependencies
- Note these as "EXTRA" — not necessarily wrong, but worth flagging

### PLACEHOLDER DETECTION (CRITICAL)

This is the most important part of the spec pass. Placeholders are the #1 source of bugs from subagent implementations.

#### What to Scan For

1. **Hardcoded arrays/objects** that should come from API, hooks, or context:
   ```typescript
   // PLACEHOLDER — data should come from useChatSessions() or API
   const items = [
     { id: 1, name: "Item 1" },
     { id: 2, name: "Item 2" },
   ];
   ```

2. **Missing hook/context imports**: If a component renders user data, does it actually import and call `useAuth()`? Or does it just render a hardcoded string?

3. **Static rendering**: Components that render hardcoded values where dynamic data is expected:
   ```tsx
   // PLACEHOLDER — should be {session.title} from props or hook
   <h2>My Script</h2>
   <span className="score">85</span>
   ```

4. **Fake handlers**: Event handlers that don't actually do anything:
   ```typescript
   // PLACEHOLDER — should call real API
   const handleDelete = () => {
     console.log("delete");
     // or: toast.success("Deleted!") without actual deletion
   };
   ```

5. **TODO/FIXME comments**: Any comment indicating incomplete work:
   ```typescript
   // TODO: implement real API call
   // FIXME: replace with actual data
   // HACK: temporary placeholder
   ```

6. **Incomplete data flow**: Data source exists (hook is imported) but data isn't actually wired through to the UI:
   ```typescript
   const { sessions } = useChatSessions(); // imported but...
   return <div>No sessions yet</div>; // ...never rendered
   ```

#### Placeholder Verdict

ANY placeholder detected = **Critical** finding and **SPEC NON-COMPLIANT** (unless the task explicitly allows stubs/placeholders for that specific item).

## Pass 2: Code Quality

Use the `gaspol-review` skill's **code-reviewer** template (`gaspol-review/code-reviewer.md`) for the full review checklist.

In addition to the standard code-reviewer checklist, pay special attention to:

1. **Code Quality**: Clean separation of concerns, proper error handling, correct TypeScript types, DRY principle, edge case handling
2. **Architecture**: Design patterns appropriate for the codebase, scalability considerations, performance implications, security posture
3. **Testing**: Real assertions (not just "renders without crashing"), edge cases covered, integration points tested, all tests passing
4. **Production Readiness**: Database migrations safe to run, backward compatibility preserved, no debug code left behind
5. **Data Integrity**: Even though the spec pass checked for placeholders, verify that data flows are complete and correct from an engineering perspective — are there race conditions? Missing loading states? Unhandled error paths?

### Context

[Include relevant project conventions from CLAUDE.md so the reviewer knows what patterns to expect:]
- [Design system rules if frontend]
- [Edge function patterns if backend]
- [Database conventions if data layer]
- [State management patterns]

## Output Format

### Requirements Checklist

| # | Requirement | Status | Notes |
|---|---|---|---|
| 1 | [requirement text] | PASS / FAIL / MISSING | [explanation if not PASS] |
| 2 | ... | ... | ... |

### Placeholder Scan Results

| File | Line(s) | Type | Description | Severity |
|---|---|---|---|---|
| [path] | [line numbers] | Hardcoded Data / Missing Import / Static Render / Fake Handler / TODO | [description] | Critical |

### Extras (Out of Scope)

| File | What | Risk |
|---|---|---|
| [path] | [what was added] | Low / Medium / High |

### Strengths

What was done well.

### Findings

ONE list, ordered by severity, each with a `file:line` reference, what is wrong, and what should be done. A spec failure (a FAIL or MISSING requirement, or any placeholder) is **Critical**.

- **Critical** — must fix before the task is complete
- **Important** — must fix before the task is complete
- **Minor** — noted and deferred; never blocks

### Recommendations

Suggestions for improvement (not blocking).

### Verdict

**Spec:** SPEC COMPLIANT or SPEC NON-COMPLIANT
**Quality:** Ready to Merge / Needs Changes / Needs Rework

[1-2 sentence summary of overall status]
