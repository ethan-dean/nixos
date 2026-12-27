{ config, ... }:

{
  flake.modules.nixos.spotify = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      spotify
    ];

    home-manager.sharedModules = [
      config.flake.modules.homeManager.spotify
    ];
  };

  flake.modules.homeManager.spotify = { pkgs, ... }:
    let
      borderlessScript = pkgs.writeShellScript "spotify-borderless" ''
        strip_spotify() {
          for id in $(${pkgs.xprop}/bin/xprop -root _NET_CLIENT_LIST 2>/dev/null | ${pkgs.gnugrep}/bin/grep -o '0x[0-9a-f]\+'); do
            if ${pkgs.xprop}/bin/xprop -id "$id" WM_CLASS 2>/dev/null | ${pkgs.gnugrep}/bin/grep -q '"spotify", "Spotify"'; then
              ${pkgs.xprop}/bin/xprop -id "$id" -f _MOTIF_WM_HINTS 32c -set _MOTIF_WM_HINTS "0x2, 0x0, 0x0, 0x0, 0x0" 2>/dev/null || true
            fi
          done
        }

        strip_spotify
        ${pkgs.xprop}/bin/xprop -spy -root _NET_CLIENT_LIST | while read -r _; do
          strip_spotify
        done
      '';
    in
    {
      # Event-driven X11 watcher that strips Spotify's window title bar/border
      # so it renders as a clean frameless rounded dark window under xfwm4/picom.
      systemd.user.services.spotify-borderless = {
        Unit = {
          Description = "Strip X11 window decorations from Spotify";
          After = [ "graphical-session.target" ];
          PartOf = [ "graphical-session.target" ];
          ConditionEnvironment = "DISPLAY";
        };
        Service = {
          ExecStart = "${borderlessScript}";
          Restart = "on-failure";
          RestartSec = 2;
        };
        Install = {
          WantedBy = [ "graphical-session.target" ];
        };
      };
    };

  flake.modules.darwin.spotify = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      spotify
    ];
  };
}
