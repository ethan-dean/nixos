#!/usr/bin/env bash
# Based on https://gist.github.com/0atman/1a5133b842f929ba4c1e195ee67599d5
# Pulls what other hosts pushed, edits /etc/nixos in vi, formats (if alejandra is
# installed), rebuilds the flake, and commits and pushes on a successful build.
set -euo pipefail

CONFIG_DIR="/etc/nixos"
LOG_FILE="/tmp/nixos-switch.log"
# Paths that trigger a rebuild when changed (flake.lock is deliberately left
# out: it is only updated by the flake update prompt at the end of this script)
WATCHED_PATHS=('*.nix' 'rebuild.sh' 'rebuild-dotfiles.sh' 'agents/')
SKIP_VI=false
NO_FLAKE_UPDATE=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    -s|--skip-vi)
      SKIP_VI=true
      shift
      ;;
    -n|--no-flake-update)
      NO_FLAKE_UPDATE=true
      shift
      ;;
    -h|--help)
      echo "Usage: rebuild [-s|--skip-vi] [-n|--no-flake-update]"
      echo "  -s, --skip-vi          Skip opening vi and rebuild existing changes in ${CONFIG_DIR}"
      echo "  -n, --no-flake-update  Skip the nix flake update prompt (defaults to No)"
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      echo "Usage: rebuild [-s|--skip-vi] [-n|--no-flake-update]" >&2
      exit 1
      ;;
  esac
done

pushd "$CONFIG_DIR" > /dev/null
trap 'popd > /dev/null' EXIT

# Exists while pulled commits haven't been switched to yet, so that a failed
# rebuild is retried even with no local changes
PENDING=$(git rev-parse --git-path rebuild-pending)

check_conflicts() {
  if [[ -n $(git ls-files --unmerged) ]]; then
    echo "Uncommitted changes conflict with what was pulled:" >&2
    git diff --name-only --diff-filter=U >&2
    echo "Fix the conflict markers, 'git add' those files, then run rebuild again." >&2
    exit 1
  fi
}

# Rebases local commits and uncommitted changes onto what other hosts pushed
sync_remote() {
  if ! git fetch --quiet; then
    echo "Warning: couldn't reach the git remote; continuing with the local copy." >&2
    return 0
  fi

  # Nothing new upstream
  if git merge-base --is-ancestor '@{upstream}' HEAD; then
    return 0
  fi

  echo "Pulling changes from the remote..."
  if ! git -c advice.mergeConflict=false rebase --quiet --autostash '@{upstream}'; then
    git rebase --abort 2> /dev/null || true
    echo "Couldn't rebase onto the remote (see above). Sort it out with 'git pull --rebase'." >&2
    exit 1
  fi
  touch "$PENDING"
  # An autostash that doesn't apply cleanly still exits successfully
  check_conflicts
}

sync_remote

# Open /etc/nixos in vi unless skipped
if [[ "$SKIP_VI" == false ]]; then
  vi .
fi

check_conflicts

# Were any watched files modified or added?
if ! git diff --quiet -- "${WATCHED_PATHS[@]}" \
  || ! git diff --cached --quiet -- "${WATCHED_PATHS[@]}" \
  || [ -n "$(git ls-files --others --exclude-standard -- "${WATCHED_PATHS[@]}")" ]; then
  # Autoformat .nix files if alejandra is installed
  if command -v alejandra > /dev/null; then
    alejandra . > /dev/null || {
      echo "Formatting failed!"
      exit 1
    }
  fi

  # Show changes
  git diff -U0 -- "${WATCHED_PATHS[@]}"

  # Stage all changes so new dendritic modules are visible to the flake
  git add -A
elif [[ ! -f $PENDING ]]; then
  echo "No changes detected, exiting."
  exit 0
fi

switch_system() {
  local label="$1"
  echo "${label} Rebuilding..."

  # Rebuild and log output; on failure, print only colored error lines and exit without committing
  if ! sudo nixos-rebuild switch --flake . &> "$LOG_FILE"; then
    echo ""
    echo "Rebuild failed! Errors (full log in ${LOG_FILE}):"
    grep --color=auto -i error "$LOG_FILE" || true
    if command -v notify-send > /dev/null; then
      notify-send -u critical -e "${label} Rebuild Failed!" --icon=dialog-error
    fi
    exit 1
  fi
  rm -f "$PENDING"
}

rebuild_and_commit() {
  local label="${1:-NixOS}"
  switch_system "$label"

  # Commit changes on successful build. There are none if it was only pulled
  # commits that needed switching to
  if ! git diff --cached --quiet; then
    # Get version number and timestamp for the commit message
    local timestamp gen
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    gen=$(nixos-rebuild list-generations | awk '/current|True/ {print $1; exit}')
    gen="${gen:-unknown}"
    git commit -m "Config ${gen} ${timestamp}"
  fi

  # Push this commit, and any whose push failed before
  if [[ -n $(git rev-list '@{upstream}..HEAD') ]] && ! git push; then
    # Another host may have pushed during the build: pull, and switch again if
    # that brought anything in
    sync_remote
    if [[ -f $PENDING ]]; then
      switch_system "$label"
    fi
    git push || echo "Warning: git push failed (commit saved locally)." >&2
  fi

  # Send desktop notification if notify-send is available
  if command -v notify-send > /dev/null; then
    notify-send -e "${label} Rebuilt OK!" --icon=software-update-available
  fi
}

rebuild_and_commit "NixOS"

# Optionally update flake inputs (defaults to No on Enter, non-TTY, or -n)
if [[ "$NO_FLAKE_UPDATE" == true ]] || [[ ! -t 0 ]]; then
  exit 0
fi

echo ""
read -r -p "Update flake inputs with nix flake update? (y/N) " reply
if [[ "$reply" =~ ^[Yy]([Ee][Ss])?$ ]]; then
  nix flake update

  if git diff --quiet -- flake.lock; then
    echo "Flake inputs are already up to date."
    exit 0
  fi

  git add flake.lock
  rebuild_and_commit "NixOS (flake update)"
fi
