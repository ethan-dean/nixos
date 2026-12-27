---
name: rebuild
description: >-
  Safely apply, validate, and commit NixOS configuration changes in /etc/nixos
  using this repo's dendritic flake workflow (format, stage, rebuild silently
  to /tmp/nixos-switch.log, show only errors on failure, commit with
  generation number + timestamp on success, and optionally update flake inputs).
---

# NixOS Rebuild Workflow

Use this procedure whenever applying changes to `/etc/nixos`.

> Do **not** run `/etc/nixos/rebuild.sh` directly from an agent session because
> it opens interactive `vi .` and blocks on a `read` prompt. Follow the steps
> below non-interactively instead.

## Configuration Layout

- Repo root: `/etc/nixos`
- Pattern: dendritic (`flake-parts` + `import-tree ./modules`).
  - Any `.nix` file under `modules/` is auto-imported as a flake-parts module.
  - Files or directories starting with `_` (such as `_hardware-configuration.nix`) are skipped by `import-tree`.
- Keep changes minimal and scoped to the relevant feature module under `modules/`.

## Steps

1. **Check for `.nix` changes** in `/etc/nixos`:
   ```bash
   git -C /etc/nixos diff --quiet -- '*.nix' \
     && git -C /etc/nixos diff --cached --quiet -- '*.nix' \
     && [ -z "$(git -C /etc/nixos ls-files --others --exclude-standard -- '*.nix')" ]
   ```
   If nothing changed, report that there are no `.nix` changes and stop.

2. **Format `.nix` files** if `alejandra` is installed:
   ```bash
   command -v alejandra > /dev/null && (cd /etc/nixos && alejandra . > /dev/null)
   ```

3. **Review and stage all changes** (required so new dendritic modules are visible to the flake):
   ```bash
   git -C /etc/nixos diff -U0 '*.nix'
   git -C /etc/nixos add -A
   ```

4. **Rebuild silently into `/tmp/nixos-switch.log`**:
   ```bash
   sudo nixos-rebuild switch --flake /etc/nixos &> /tmp/nixos-switch.log
   ```
   - **On failure:** Do **not** commit. Show only the error lines:
     ```bash
     grep --color=auto -i error /tmp/nixos-switch.log || true
     ```
     Send a critical notification if available:
     ```bash
     command -v notify-send > /dev/null && notify-send -u critical -e "NixOS Rebuild Failed!" --icon=dialog-error
     ```
     Fix the reported errors before retrying.

5. **On success, commit with generation number and timestamp**:
   ```bash
   timestamp=$(date '+%Y-%m-%d %H:%M:%S')
   gen=$(nixos-rebuild list-generations | awk '/current|True/ {print $1; exit}')
   gen="${gen:-unknown}"
   git -C /etc/nixos commit -m "Config ${gen} ${timestamp}"
   command -v notify-send > /dev/null && notify-send -e "NixOS Rebuilt OK!" --icon=software-update-available
   ```

6. **Offer to update flake inputs**:
   Ask the user whether they want to run `nix flake update` (default: **No**).
   If they answer yes:
   - Run `nix flake update` in `/etc/nixos`.
   - If `git -C /etc/nixos diff --quiet -- flake.lock`, report that flake inputs are already up to date and stop.
   - Otherwise `git -C /etc/nixos add flake.lock` and repeat steps 4 and 5 (using `"NixOS (flake update)"` as the notification label).
