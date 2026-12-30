#!/usr/bin/env bash
# Pulls what other hosts pushed, moves the dotfiles flake input to the newest
# pushed commit, switches to it, and commits and pushes the updated flake.lock.
set -euo pipefail

LOG_FILE="/tmp/nixos-switch.log"

cd /etc/nixos

# The switch builds whatever is on disk, so don't mix in unfinished changes
if [[ -n $(git status --porcelain) ]]; then
  echo "/etc/nixos has uncommitted changes. Run rebuild first." >&2
  exit 1
fi

source ./git-sync.sh
# Start from the newest lock file, so that pushing this one doesn't conflict
sync_remote || {
  echo "Couldn't pull from the git remote (see above)." >&2
  exit 1
}

switch_system() {
  echo "NixOS (dotfiles) Rebuilding..."
  if ! sudo nixos-rebuild switch --flake . &> "$LOG_FILE"; then
    echo ""
    echo "Rebuild failed! Errors (full log in ${LOG_FILE}):"
    grep --color=auto -i error "$LOG_FILE" || true
    exit 1
  fi
  rm -f "$PENDING"
}

# Until the new lock file is committed, any exit puts the old one back
trap 'git checkout --quiet -- flake.lock' EXIT

nix flake update dotfiles

# Switch even if the lock didn't move: the weekly upgrade may have locked a
# newer commit that only takes effect at the next boot
switch_system

if git diff --quiet -- flake.lock; then
  echo "Dotfiles were already at the newest commit."
else
  git commit --quiet -m "Update dotfiles $(date '+%Y-%m-%d %H:%M:%S')" -- flake.lock
  echo "Dotfiles updated."
fi
trap - EXIT

# Also retries a push that failed last time
if ! git push --quiet; then
  # Another host may have pushed during the build: pull, and switch again if
  # that brought anything in
  if sync_remote; then
    if [[ -f $PENDING ]]; then
      switch_system
    fi
    git push --quiet || echo "Warning: git push failed (commit saved locally)." >&2
  else
    echo "Warning: git push failed (commit saved locally)." >&2
  fi
fi
