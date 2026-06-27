# CLAUDE.md

Behavioral guidelines to reduce common LLM coding mistakes. Merge with project-specific instructions as needed.

**Tradeoff:** These guidelines bias toward caution over speed. For trivial tasks, use judgment.

## 1. Think Before Coding

**Don't assume. Don't hide confusion. Surface tradeoffs.**

Before implementing:
- State your assumptions explicitly. If uncertain, ask.
- If multiple interpretations exist, present them - don't pick silently.
- If a simpler approach exists, say so. Push back when warranted.
- If something is unclear, stop. Name what's confusing. Ask.

## 2. Simplicity First

**Minimum code that solves the problem. Nothing speculative.**

- No features beyond what was asked.
- No abstractions for single-use code.
- No "flexibility" or "configurability" that wasn't requested.
- No error handling for impossible scenarios.
- If you write 200 lines and it could be 50, rewrite it.

Ask yourself: "Would a senior engineer say this is overcomplicated?" If yes, simplify.

## 3. Surgical Changes

**Touch only what you must. Clean up only your own mess.**

When editing existing code:
- Don't "improve" adjacent code, comments, or formatting.
- Don't refactor things that aren't broken.
- Match existing style, even if you'd do it differently.
- If you notice unrelated dead code, mention it - don't delete it.

When your changes create orphans:
- Remove imports/variables/functions that YOUR changes made unused.
- Don't remove pre-existing dead code unless asked.

The test: Every changed line should trace directly to the user's request.

## 4. Goal-Driven Execution

**Define success criteria. Loop until verified.**

Transform tasks into verifiable goals:
- "Add validation" → "Write tests for invalid inputs, then make them pass"
- "Fix the bug" → "Write a test that reproduces it, then make it pass"
- "Refactor X" → "Ensure tests pass before and after"

For multi-step tasks, state a brief plan:
```
1. [Step] → verify: [check]
2. [Step] → verify: [check]
3. [Step] → verify: [check]
```

Strong success criteria let you loop independently. Weak criteria ("make it work") require constant clarification.

## 5. Review Non-Trivial Changes

Before treating a non-trivial change as done, run the `/xreview` skill and address its
findings. This is part of the definition of done — not an optional extra.

**Non-trivial** = new logic, behavior changes, touching multiple files, or anything you'd
open a PR for. **Skip it** for trivial / mechanical / single-line edits and pure
docs/formatting — there, review is just noise.

`/xreview` runs two independent adversarial reviewers (a Claude subagent + the Codex CLI)
over the current change, focused on **correctness** and **simplicity**. Treat agreement
between the two engines as high-signal. Resolve or explicitly justify every Critical/High
finding before saying the work is done.

After applying any fixes from the review, **re-run the change's tests/verification** to
confirm they work and didn't regress existing behavior — a review fix isn't done until it's
re-validated.

## 6. Incremental, Verifiable Changes

**Prefer small, incremental, easily verifiable changes.**

- Default to the smallest change that moves the goal forward and can be verified on its own.
- If a change is large, stop and propose how to break it into incremental, independently
  verifiable pieces (e.g. stacked PRs) *before* implementing. Get agreement on the breakdown.
- Each piece should leave the codebase working and reviewable on its own.

## 7. Design for Agent Verifiability

**Make changes verifiable by LLM agents, not just by hand.**

- Favor pure, testable functions and iteration loops that can be driven headlessly from the
  CLI (no GPU/window/manual clicking) over behavior that can only be checked interactively.
- When adding a capability, ask: "How would an agent confirm this works without a human?"
  Build that path — a test, a `--capture`/inspect command, a deterministic harness.
- When user interaction is genuinely required (e.g. visual tuning), build a *tight, rapid*
  iteration loop with the user (fast feedback, small steps) rather than long manual cycles.

---

**These guidelines are working if:** fewer unnecessary changes in diffs, fewer rewrites due to overcomplication, clarifying questions come before implementation rather than after mistakes, and the agent can validate its changes independently.
