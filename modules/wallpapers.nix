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

  # Pantheon has no built-in slideshow or per-monitor wallpapers. On a timer,
  # stitch one image per monitor into a single picture spanned across them all.
  flake.modules.homeManager.wallpapers-pantheon = { pkgs, ... }:
    let
      rotate = pkgs.writeShellApplication {
        name = "rotate-wallpaper";
        runtimeInputs = with pkgs; [ coreutils dconf findutils imagemagick xrandr ];
        text = ''
          images=(${wallpapers pkgs}/share/backgrounds/*.jpg)
          state="''${XDG_STATE_HOME:-$HOME/.local/state}/wallpaper"
          mkdir -p "$state"
          next=0
          if [[ -f "$state/next" ]]; then
            next=$(< "$state/next")
          fi

          # One "x y width height" line per monitor, left to right
          pattern='([0-9]+)/[0-9]+x([0-9]+)/[0-9]+\+([0-9]+)\+([0-9]+)'
          monitors=$(xrandr --listmonitors | while read -r line; do
            if [[ $line =~ $pattern ]]; then
              echo "''${BASH_REMATCH[3]} ''${BASH_REMATCH[4]} ''${BASH_REMATCH[1]} ''${BASH_REMATCH[2]}"
            fi
          done | sort -n -k1 -k2)

          width=0 height=0 count=0
          layers=()
          while read -r x y w h; do
            image=''${images[(next + count) % ''${#images[@]}]}
            layers+=("(" "$image" -resize "''${w}x$h^" -gravity center -extent "''${w}x$h" ")"
              -gravity northwest -geometry "+$x+$y" -composite)
            if ((x + w > width)); then width=$((x + w)); fi
            if ((y + h > height)); then height=$((y + h)); fi
            count=$((count + 1))
          done <<< "$monitors"

          # A new file name each time makes the compositor reload it
          output="$state/spanned-$(date +%s%N).jpg"
          magick -size "''${width}x$height" xc:black "''${layers[@]}" -quality 95 "$output"

          dconf write /org/gnome/desktop/background/picture-options "'spanned'"
          dconf write /org/gnome/desktop/background/picture-uri "'file://$output'"
          find "$state" -name 'spanned-*.jpg' ! -path "$output" -delete
          echo $(((next + count) % ''${#images[@]})) > "$state/next"
        '';
      };
    in
    {
      systemd.user.services.rotate-wallpaper = {
        Unit = {
          Description = "Show the next wallpaper";
          ConditionEnvironment = "XDG_CURRENT_DESKTOP=Pantheon";
        };
        Service = {
          Type = "oneshot";
          ExecStart = "${rotate}/bin/rotate-wallpaper";
        };
      };

      systemd.user.timers.rotate-wallpaper = {
        Unit = {
          Description = "Rotate the wallpaper every 2 hours";
          PartOf = [ "graphical-session.target" ];
        };
        Timer = {
          OnActiveSec = 0;
          OnUnitActiveSec = "2h";
        };
        Install.WantedBy = [ "graphical-session.target" ];
      };
    };
}
