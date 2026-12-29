#!/usr/bin/env bash
# Moves the dotfiles flake input to the newest pushed commit, switches to it, and
# commits and pushes the updated flake.lock.
set -euo pipefail

LOG_FILE="/tmp/nixos-switch.log"

cd /etc/nixos

# The switch builds whatever is on disk, so don't mix in unfinished changes
if [[ -n $(git status --porcelain) ]]; then
  echo "/etc/nixos has uncommitted changes. Run rebuild first." >&2
  exit 1
fi

# Until the new lock file is committed, any exit puts the old one back
trap 'git checkout --quiet -- flake.lock' EXIT

nix flake update dotfiles

# Switch even if the lock didn't move: the weekly upgrade may have locked a
# newer commit that only takes effect at the next boot
echo "NixOS (dotfiles) Rebuilding..."
if ! sudo nixos-rebuild switch --flake . &> "$LOG_FILE"; then
  echo ""
  echo "Rebuild failed! Errors (full log in ${LOG_FILE}):"
  grep --color=auto -i error "$LOG_FILE" || true
  exit 1
fi

if git diff --quiet -- flake.lock; then
  echo "Dotfiles were already at the newest commit."
else
  git commit --quiet -m "Update dotfiles $(date '+%Y-%m-%d %H:%M:%S')" -- flake.lock
  echo "Dotfiles updated."
fi
trap - EXIT

# Also retries a push that failed last time
git push --quiet || echo "Warning: git push failed (commit saved locally)." >&2
