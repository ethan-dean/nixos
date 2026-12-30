# Pulling what other hosts pushed, shared by rebuild.sh, rebuild-dotfiles.sh and
# the weekly auto-upgrade. Source it from the repo root.

# Exists while pulled commits haven't been built into the system, so that a
# failed rebuild is retried even with no local changes
PENDING=$(git rev-parse --git-path rebuild-pending)

# Rebases local commits and uncommitted changes onto the remote's. Returns 1 if
# the remote can't be reached, and 2 if local commits conflict with it.
sync_remote() {
  git fetch --quiet || return 1

  # Nothing new upstream
  if git merge-base --is-ancestor '@{upstream}' HEAD; then
    return 0
  fi

  echo "Pulling changes from the remote..."
  if ! git -c advice.mergeConflict=false rebase --quiet --autostash '@{upstream}'; then
    git rebase --abort 2> /dev/null || true
    echo "Couldn't rebase onto the remote (see above). Sort it out with 'git pull --rebase'." >&2
    return 2
  fi
  touch "$PENDING"
}
