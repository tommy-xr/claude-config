---
name: xreview
description: >-
  Cross-engine adversarial code review. Spins up two independent reviewers in
  parallel — a Claude subagent and the Codex CLI (`codex exec review`) — over the
  current change, focused on correctness and simplicity, then synthesizes their
  findings. Stack-aware: by default reviews the current branch against its PARENT
  (the PR base ref), not main. Use before committing/pushing or opening a PR on a
  non-trivial change, or whenever asked to review a diff, branch, commit, or PR.
  Optional `--media <paths>` adds visual verification of a rendering change: both
  reviewers look at the supplied screenshots/GIFs and check the output actually
  exercises the feature the diff claims.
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

**Optional `--media <paths>` (visual changes).** A comma-separated list of local
image/GIF paths (screenshots/GIFs of a rendering change). It's a modifier, not a
scope — combine it with any scope above (e.g. `pr 151 --media a.gif,b.png`, or
alone for the auto scope). When present, **both reviewers** also *look at* the
media and verify the rendered output actually exercises and matches the feature
the diff claims — the Claude subagent via `Read`, Codex via its `-i/--image` flag
(both are image-capable). For animation, supply a couple of **stills captured at
different times** in addition to the GIF: a single image is one frame, so motion
(e.g. scrolling) must be evidenced by comparing distinct stills. Pass those static
stills to Codex via `-i` — a GIF attaches as its first frame only.

## Step 2 — Launch both reviewers IN PARALLEL

Issue both calls **in the same message** so they run concurrently. (If Codex is
slow, run it as a background Bash command and collect it after the Claude
subagent returns.)

### Reviewer A — Claude subagent (Agent tool)

Spawn a `general-purpose` subagent. Give it the resolved scope, the exact git
commands to inspect it, and the shared adversarial brief below. Tell it to read
surrounding code as needed and return a structured findings list.

**Visual verification (only when `--media` was given).** Also pass the media paths
to this subagent and tell it to `Read` each one and add a third axis (the *same*
axis goes to Codex — see Reviewer B — so a visual finding both raise is [AGREED]):

> 3. **Visual correctness** — does the rendered output actually show the feature
>    the diff claims, and does it look right? Cite concretely what each image
>    does/does not show. If the claimed feature isn't visible, looks broken, or the
>    frames don't reflect the stated behavior (e.g. no motion across frames that
>    should animate), that's a **High** finding. Don't rubber-stamp — a pretty
>    image that doesn't exercise the changed code is still a finding.

### Reviewer B — Codex CLI (Bash)

Use general `codex exec` (read-only) and put **both the scope and the adversarial
brief in the prompt** — tell Codex the git range to inspect. `-o` writes the final
message to a file; read it back after the command exits. When `--media` was given,
attach the static stills with `-i` so Codex runs the **same** visual axis (3) as
the Claude reviewer, and add the visual instruction to its prompt.

```sh
codex exec -C "$(git rev-parse --show-toplevel)" \
  -s read-only -c model_reasoning_effort="medium" -o /tmp/xreview-codex.md \
  "In this repo, review ONLY the changes from \`git diff <BASE>...HEAD\` (and \`git status\`
   for uncommitted edits). Read surrounding code as needed. NOTE: the code already builds
   and tests pass, so do not report compile-error guesses unless proven from the code.
   <adversarial brief>. The attached images are the rendered output of this change at
   different times — also check axis 3 (visual correctness): do they show the claimed
   feature, and do the stills differ as the animation/scroll claim implies?
   Output findings grouped by severity." \
  -i /tmp/shot-t0.png -i /tmp/shot-t2.png < /dev/null   # only with --media; stills, NOT the GIF
```

> **Arg-order gotcha (cost two whole runs to find).** `-i, --image <FILE>...` is
> *greedy variadic* — it keeps eating following args, so `-i a.png b.png "PROMPT"`
> swallows the prompt as a third "image", leaving none. Codex then reads the prompt
> from stdin, finds `/dev/null`, runs with **no prompt**, and falls back to resuming
> a prior session / stored goal — silently reviewing a *different repo*. Worse, that
> poisons Codex's session state, so the *next* run can inherit the wrong project too.
> Defenses, all applied above: (1) put the **positional prompt first**; (2) use a
> **separate `-i` per file** at the end; (3) pin the working root with **`-C <repo>`**.
> Always sanity-check the output references *this* change — a review citing unrelated
> files means the prompt was dropped (re-run with the clean arg order).

Two hard-won defaults, both required:

- **`< /dev/null` (close stdin).** Without it, `codex exec` can block indefinitely on
  stdin (especially when backgrounded) — it sits at ~0% CPU producing no output. Always
  redirect stdin from `/dev/null`.
- **`model_reasoning_effort="medium"`.** At `low`, Codex emits plausible-but-wrong
  findings (e.g. false "won't compile" claims). Medium is the floor for trustworthy
  review. The `NOTE` that the code builds/tests pass further suppresses compile-guess noise.

If it's slow, run it as a background Bash command (still with `< /dev/null`) and collect
`/tmp/xreview-codex.md` once it finishes. Cap it with `timeout` so a stall can't wedge the
skill.

> **Do NOT use `codex exec review --base <BRANCH> "<prompt>"`.** In current Codex,
> the scope flags (`--base` / `--uncommitted` / `--commit`) are *mutually
> exclusive* with a custom `[PROMPT]` — combining them errors out. The built-in
> `codex exec review --base <BRANCH>` (no prompt) works but uses Codex's own review
> instructions, losing the shared adversarial/simplicity framing. Embedding the
> range in a plain `codex exec` prompt (above) keeps both engines symmetric.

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
4. Include any **visual-correctness** findings (from `--media`) here too. Both
   engines are image-capable, so a visual issue both raise is **[AGREED]** like any
   other; these cite the image instead of a `file:line` but rank by severity the same.
5. End with a one-line **verdict**: ship as-is, or fix-first — plus the count of
   agreed Critical/High issues.

## Step 4 — After acting on findings, re-validate

If you apply fixes in response to the review, **re-run the change's verification**
(its tests, build, and/or the relevant CLI/inspect command) to confirm the fixes
work *and* didn't regress existing behavior. A review fix is not done until it's
re-validated — fixing one issue commonly introduces another. For substantial
fixes, re-run `/xreview` on the updated change.

## Failure handling

- **Codex unavailable** (`codex` not installed, not authenticated, or it errors):
  note it briefly and proceed with the Claude review alone. Do not fail the skill.
- **No changes in scope:** say so and stop.
- Keep the synthesized report focused — the goal is actionable findings, not a
  transcript of both raw reviews.
