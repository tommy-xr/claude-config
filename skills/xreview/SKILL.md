---
name: xreview
description: >-
  Cross-engine adversarial code review. Spins up two independent reviewers in
  parallel — a Claude subagent and the Codex CLI (`codex exec review`) — over the
  current change, focused on correctness and simplicity, then synthesizes their
  findings. Stack-aware: by default reviews the current branch against its PARENT
  (the PR base ref), not main. Use before committing/pushing or opening a PR on a
  non-trivial change, or whenever asked to review a diff, branch, commit, or PR.
---

# xreview — cross-engine adversarial review

Review the current change with **two independent engines** running in parallel,
then synthesize. The value is model diversity: a Claude subagent and the Codex
CLI review the same scope independently, and **findings both engines raise are
high-confidence**. Both reviewers target the same two axes — **correctness** and
**simplicity**.

Follow these steps in order.

## Step 1 — Resolve the review scope (stack-aware)

The default is **stack-aware**: review what *this branch* adds on top of its
parent, not everything since `main`. Resolve scope from the skill argument:

| Argument | Scope |
| --- | --- |
| *(none)* | Auto: see resolution below |
| `staged` | Staged changes only (`git diff --cached`) |
| `uncommitted` / `working` | Staged + unstaged + untracked working-tree changes |
| `<branch>` (e.g. `main`) | Current branch vs that base branch |
| `commit <sha>` | The changes introduced by that single commit |
| `pr <N>` | GitHub PR #N (check it out / fetch its diff) |

**Auto resolution (no argument):**

1. Determine the **base** (the stack parent):
   ```sh
   BASE=$(gh pr view --json baseRefName -q .baseRefName 2>/dev/null)
   # Fallbacks if there is no open PR for this branch:
   #   - default branch:  git symbolic-ref --short refs/remotes/origin/HEAD  (e.g. origin/main)
   #   - last resort:     main
   ```
   In a stacked-PR workflow each PR's base ref **is** the branch below it, so this
   reviews only the current slice of the stack.
2. Scope = the branch diff `BASE...HEAD` **plus** any uncommitted working-tree
   changes (so in-progress edits are reviewed too).
3. If the resolved scope is empty (no changes), say so and stop — nothing to review.

Print the resolved scope (base + range) before reviewing, so it's clear what was
covered.

## Step 2 — Launch both reviewers IN PARALLEL

Issue both calls **in the same message** so they run concurrently. (If Codex is
slow, run it as a background Bash command and collect it after the Claude
subagent returns.)

### Reviewer A — Claude subagent (Agent tool)

Spawn a `general-purpose` subagent. Give it the resolved scope, the exact git
commands to inspect it, and the shared adversarial brief below. Tell it to read
surrounding code as needed and return a structured findings list.

### Reviewer B — Codex CLI (Bash)

```sh
codex exec review --base "<BASE>" -o /tmp/xreview-codex.md "<adversarial brief>"
# variants:
#   uncommitted:  codex exec review --uncommitted -o /tmp/xreview-codex.md "..."
#   single commit: codex exec review --commit <sha>  -o /tmp/xreview-codex.md "..."
```

`codex exec review` is non-interactive and read-only (it only inspects the diff).
`-o` writes the final review to the file; read it back after the command exits.

### Shared adversarial brief (give to BOTH reviewers verbatim)

> You are an adversarial code reviewer. Assume the change is flawed and your job
> is to find the strongest, most concrete problems before it ships. Review along
> two axes:
>
> 1. **Correctness** — logic errors, edge cases, off-by-one, bad error handling,
>    race conditions, API misuse, broken invariants, security issues, anything
>    that makes the change wrong or risky.
> 2. **Simplicity** — unnecessary complexity, over-abstraction, dead code,
>    duplication, a simpler equivalent approach, scope creep beyond the task.
>
> For each finding give: `file:line`, a one-line description, severity
> (Critical / High / Medium / Low), and a concrete fix. Cite the specific code as
> evidence. Skip pure style/formatting nits unless they cause bugs. Do NOT invent
> problems — if the change is clean, say so plainly. Be specific and terse.

## Step 3 — Synthesize

After both reviewers return:

1. Merge findings by location. Tag any issue raised by **both** engines as
   **[AGREED]** — these are the highest-confidence findings.
2. Drop duplicates and nits.
3. Present a single severity-ranked list (Critical → High → Medium). For each:
   location, the problem, which engine(s) flagged it, and the recommended fix.
4. End with a one-line **verdict**: ship as-is, or fix-first — plus the count of
   agreed Critical/High issues.

## Failure handling

- **Codex unavailable** (`codex` not installed, not authenticated, or it errors):
  note it briefly and proceed with the Claude review alone. Do not fail the skill.
- **No changes in scope:** say so and stop.
- Keep the synthesized report focused — the goal is actionable findings, not a
  transcript of both raw reviews.
