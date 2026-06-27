#!/usr/bin/env bash
# Symlink this repo's CLAUDE.md and skills/ into ~/.claude so Claude Code picks
# them up globally. Idempotent: re-running re-links; pre-existing real files are
# backed up to *.bak.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLAUDE_DIR="$HOME/.claude"
mkdir -p "$CLAUDE_DIR"

link() {
  local src="$1" dst="$2"
  if [ -L "$dst" ]; then
    rm "$dst"
  elif [ -e "$dst" ]; then
    echo "Backing up existing $dst -> $dst.bak"
    mv "$dst" "$dst.bak"
  fi
  ln -s "$src" "$dst"
  echo "Linked $dst -> $src"
}

link "$REPO_DIR/CLAUDE.md" "$CLAUDE_DIR/CLAUDE.md"
link "$REPO_DIR/skills"    "$CLAUDE_DIR/skills"

echo "Done. Start a new Claude Code session to pick up the changes."
