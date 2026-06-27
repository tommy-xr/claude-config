# claude-config

My global [Claude Code](https://claude.com/claude-code) configuration: a shared
`CLAUDE.md` plus custom skills, version-controlled in one place and symlinked
into `~/.claude`.

## Layout

```
CLAUDE.md            # Global behavioral guidelines, loaded in every session
skills/
  xreview/SKILL.md   # /xreview — cross-engine adversarial code review
install.sh           # Symlinks CLAUDE.md and skills/ into ~/.claude
```

## Install

```sh
./install.sh
```

This creates:
- `~/.claude/CLAUDE.md`  → `CLAUDE.md`
- `~/.claude/skills`     → `skills/`

Any existing real files are backed up to `*.bak`. Start a new Claude Code
session afterward. Because `~/.claude/skills` is a symlink to this repo, **any
skill added here is picked up automatically** — no per-skill registration.

## Skills

### `/xreview` — cross-engine adversarial review

Reviews the current change with **two independent engines in parallel** — a
Claude subagent and the Codex CLI (`codex exec review`) — then synthesizes their
findings. Both target **correctness** and **simplicity**; findings raised by both
engines are treated as high-confidence.

- **Stack-aware:** defaults to reviewing the current branch against its *parent*
  (the PR base ref via `gh pr view --json baseRefName`), not `main` — correct for
  stacked-PR workflows.
- **Scopes:** `/xreview` (auto), `/xreview staged`, `/xreview uncommitted`,
  `/xreview <branch>`, `/xreview commit <sha>`, `/xreview pr <N>`.
- **Requirements:** [`codex`](https://github.com/openai/codex) on `PATH` and
  authenticated (degrades gracefully to Claude-only if absent); `gh` for PR-base
  detection.

`CLAUDE.md` instructs the agent to run `/xreview` proactively on non-trivial
changes, so it runs without manual triggering.

## Adding a skill

Create `skills/<name>/SKILL.md` with YAML frontmatter (`name`, `description`).
The `description` is what Claude uses to decide when the skill is relevant, so
make it specific. It's available next session — no reinstall needed.
