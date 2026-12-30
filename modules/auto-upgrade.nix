{ config, ... }:

let
  # The only host that upgrades, even if others import this. They get its
  # flake.lock when they next rebuild; two upgrading would conflict over it
  upgradeHost = "ethan-home-pc";
in
{
  flake.modules.nixos.auto-upgrade = {
    # Keep 30 days of old system versions to roll back to
    nix.gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 30d";
    };

    home-manager.sharedModules = [
      config.flake.modules.homeManager.auto-upgrade
    ];
  };

  # A user service, so it can use deane's git key and send notifications. It
  # relies on the passwordless nixos-rebuild rule in rebuild.nix.
  flake.modules.homeManager.auto-upgrade = { pkgs, lib, osConfig, ... }:
    let
      upgrade = pkgs.writeShellApplication {
        name = "auto-upgrade";
        runtimeInputs = with pkgs; [ coreutils git libnotify networkmanager nix openssh ];
        text = ''
          cd /etc/nixos
          notify() { notify-send -a "NixOS upgrade" "$@" || true; }
          failed() { notify -u critical "$1" "Details: journalctl --user -u auto-upgrade"; }

          nm-online -q -t 300 || { failed "Upgrade skipped: no network"; exit 1; }

          # Announce newer releases. Branches appear before the release is out,
          # so only count one once its release month is over.
          current=${osConfig.system.nixos.release}
          newest=$current
          today=$(date +%y.%m)
          branches=$(git ls-remote --heads https://github.com/NixOS/nixpkgs 'nixos-??.??') || branches=""
          while read -r _ ref; do
            version=''${ref#refs/heads/nixos-}
            if [[ $version > $newest && $version < $today ]]; then
              newest=$version
            fi
          done <<< "$branches"
          if [[ $newest != "$current" ]]; then
            notify -u critical "NixOS $newest is out" "You are on $current. Release upgrades are not automatic."
          fi

          if [[ -n $(git status --porcelain) ]]; then
            notify "Upgrade skipped" "/etc/nixos has uncommitted changes."
            exit 0
          fi

          # Start from what other hosts pushed
          # shellcheck source=/dev/null
          source ./git-sync.sh
          sync_remote || { failed "Upgrade skipped: couldn't pull from git"; exit 1; }

          # Until the new lock file is committed, any exit puts the old one back
          restore() {
            git checkout --quiet -- flake.lock
            failed "Upgrade failed, nothing changed"
          }
          trap restore EXIT

          nix flake update
          # Build if there is a new lock file, or pulled commits not built yet
          if ! git diff --quiet -- flake.lock || [[ -f $PENDING ]]; then
            /run/wrappers/bin/sudo /run/current-system/sw/bin/nixos-rebuild boot --flake .
            rm -f "$PENDING"
            if ! git diff --quiet -- flake.lock; then
              git commit --quiet -m "Auto upgrade $(date '+%Y-%m-%d %H:%M:%S')" -- flake.lock
            fi
            notify "System upgraded" "Reboot to start using the new version."
          fi
          trap - EXIT

          # Also retries a push that failed last time. If another host pushed
          # during the build, pull and try once more
          git push --quiet || { sync_remote && git push --quiet; } \
            || failed "Upgraded, but git push failed"
        '';
      };
    in
    lib.mkIf (osConfig.networking.hostName == upgradeHost) {
      systemd.user.services.auto-upgrade = {
        Unit.Description = "Update flake inputs and build the next boot's system";
        Service = {
          Type = "oneshot";
          ExecStart = "${upgrade}/bin/auto-upgrade";
        };
      };

      systemd.user.timers.auto-upgrade = {
        Unit.Description = "Weekly system upgrade";
        Timer = {
          OnCalendar = "weekly";
          # Catch up at the next login if the PC was off
          Persistent = true;
        };
        Install.WantedBy = [ "timers.target" ];
      };
    };
}
