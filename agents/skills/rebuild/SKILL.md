---
name: rebuild
description: >-
  Safely apply, validate, and commit NixOS configuration changes in /etc/nixos
  using `rebuild -s -n` (skip vi, skip flake update prompt, rebuild silently
  to /tmp/nixos-switch.log, show only errors on failure, commit with
  generation number + timestamp, and push on success).
---

# NixOS Rebuild Workflow

Use this procedure whenever applying changes to `/etc/nixos`.

## Configuration Layout

- Repo root: `/etc/nixos`
- Pattern: dendritic (`flake-parts` + `import-tree ./modules`).
  - Any `.nix` file under `modules/` is auto-imported as a flake-parts module.
  - Files or directories starting with `_` (such as `_hardware-configuration.nix`) are skipped by `import-tree`.
- Keep changes minimal and scoped to the relevant feature module under `modules/`.

## Steps

1. **Only make user-approved changes** under `/etc/nixos`. Do not make unrequested edits, speculative cleanups, or modify unrelated modules. If you notice other changes you'd like to make, propose them and wait for explicit approval before editing or rebuilding.
2. Run:
   ```bash
   rebuild -s -n
   ```
   - `-s` / `--skip-vi` skips opening `vi .` and uses the changes already on disk.
   - `-n` / `--no-flake-update` declines the `nix flake update` prompt automatically.
   - `rebuild.sh` handles checking for changes to `.nix` files, `rebuild.sh`, `rebuild-dotfiles.sh`, or `agents/`, optional `alejandra` formatting, printing a `git diff -U0` of those paths, `git add -A`, silent rebuild to `/tmp/nixos-switch.log`, colored error-only output on failure (without committing), committing `"Config <gen> <YYYY-MM-DD> <HH:MM:SS>"` and pushing on success, and `notify-send`.
3. If `rebuild -s -n` fails:
   - Fix the reported error lines (check `/tmp/nixos-switch.log` if more context is needed) and re-run `rebuild -s -n`.
   - If `sudo` prompts for a password in a non-interactive session, stop and ask the user to run `rebuild -s -n` in their terminal.
4. Do **not** edit `flake.lock` or run `nix flake update`. The user updates flake inputs through the prompt at the end of a manual `rebuild`. The exception: when the user asks to update their dotfiles, run `rebuild-dotfiles`, which updates only the `dotfiles` input, switches, commits, and pushes.
