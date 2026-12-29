#!/usr/bin/env bash
# Based on https://gist.github.com/0atman/1a5133b842f929ba4c1e195ee67599d5
# Edits /etc/nixos in vi, formats (if alejandra is installed), rebuilds the
# flake, and commits changes to git on a successful build.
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

# Open /etc/nixos in vi unless skipped
if [[ "$SKIP_VI" == false ]]; then
  vi .
fi

# Early return if no watched files were modified or added
if git diff --quiet -- "${WATCHED_PATHS[@]}" \
  && git diff --cached --quiet -- "${WATCHED_PATHS[@]}" \
  && [ -z "$(git ls-files --others --exclude-standard -- "${WATCHED_PATHS[@]}")" ]; then
  echo "No changes detected, exiting."
  exit 0
fi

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

rebuild_and_commit() {
  local label="${1:-NixOS}"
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

  # Get version number and timestamp for the commit message
  local timestamp gen
  timestamp=$(date '+%Y-%m-%d %H:%M:%S')
  gen=$(nixos-rebuild list-generations | awk '/current|True/ {print $1; exit}')
  gen="${gen:-unknown}"

  # Commit and push changes on successful build
  git commit -m "Config ${gen} ${timestamp}"
  if ! git push; then
    echo "Warning: git push failed (commit saved locally)." >&2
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
