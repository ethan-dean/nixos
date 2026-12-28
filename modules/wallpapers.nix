{ config, ... }:

let
  # Images live in /etc/nixos/wallpapers. They are installed as regular files
  # because elementary's wallpaper picker skips symlinks.
  wallpapers = pkgs:
    pkgs.runCommandLocal "wallpapers" { } ''
      install -Dm644 -t $out/share/backgrounds ${../wallpapers}/*.jpg
    '';
in
{
  # Desktop-agnostic: offer the images to any wallpaper picker. Added to
  # XDG_DATA_DIRS directly, as systemPackages would symlink them.
  flake.modules.nixos.wallpapers = { pkgs, ... }: {
    environment.sessionVariables.XDG_DATA_DIRS = [ "${wallpapers pkgs}/share" ];
  };

  flake.modules.nixos.pantheon = {
    imports = [ config.flake.modules.nixos.wallpapers ];

    home-manager.sharedModules = [
      config.flake.modules.homeManager.wallpapers-pantheon
    ];
  };

  # Pantheon has no built-in slideshow, so step through the images on a timer
  flake.modules.homeManager.wallpapers-pantheon = { pkgs, ... }:
    let
      rotate = pkgs.writeShellScript "rotate-wallpaper" ''
        key=/org/gnome/desktop/background/picture-uri
        images=(${wallpapers pkgs}/share/backgrounds/*.jpg)
        current="$(${pkgs.dconf}/bin/dconf read "$key")"
        current="''${current%\'}"

        # Pick the image after the current one, or the first one otherwise
        next=0
        for i in "''${!images[@]}"; do
          if [[ "''${current##*/}" == "''${images[i]##*/}" ]]; then
            next=$(( (i + 1) % ''${#images[@]} ))
          fi
        done

        ${pkgs.dconf}/bin/dconf write "$key" "'file://''${images[next]}'"
      '';
    in
    {
      systemd.user.services.rotate-wallpaper = {
        Unit = {
          Description = "Show the next wallpaper";
          ConditionEnvironment = "XDG_CURRENT_DESKTOP=Pantheon";
        };
        Service = {
          Type = "oneshot";
          ExecStart = "${rotate}";
        };
      };

      systemd.user.timers.rotate-wallpaper = {
        Unit = {
          Description = "Rotate the wallpaper every 30 minutes";
          PartOf = [ "graphical-session.target" ];
        };
        Timer = {
          OnActiveSec = 0;
          OnUnitActiveSec = "30min";
        };
        Install.WantedBy = [ "graphical-session.target" ];
      };
    };
}
