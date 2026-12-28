{ config, ... }:

{
  # A second login session next to the desktop, standing in for AeroSpace.
  # Keybinds follow aerospace/aerospace.toml in the dotfiles repo: its alt is
  # $alt here, and macOS's cmd is $cmd.
  flake.modules.nixos.sway = {
    programs.sway = {
      enable = true;
      wrapperFeatures.gtk = true;
    };

    home-manager.sharedModules = [
      config.flake.modules.homeManager.sway
    ];
  };

  flake.modules.homeManager.sway = { pkgs, lib, config, osConfig, ... }:
    let
      # The parts of AeroSpace's commands that Sway has no single command for
      aerospace = pkgs.writeShellApplication {
        name = "sway-aerospace";
        runtimeInputs = [ pkgs.jq osConfig.programs.sway.package ];
        text = ''
          focused() { swaymsg -t get_tree | jq -r 'first(.. | objects | select(.focused == true)) | .id'; }
          workspace() { swaymsg -t get_workspaces | jq -r '.[] | select(.focused) | .name'; }

          case $1 in
            # join <left|down|up|right>: group with the neighbor on that side
            join)
              from=$(focused)
              before=$(workspace)
              swaymsg -q focus "$2"
              if [[ $(focused) == "$from" || $(workspace) != "$before" ]]; then
                swaymsg -q "[con_id=$from] focus"
                exit 0
              fi
              case $2 in
                left | right) split=splitv ;;
                *) split=splith ;;
              esac
              swaymsg -q "$split; mark --add _join; [con_id=$from] focus; move container to mark _join"
              swaymsg -q "unmark _join; [con_id=$from] focus"
              ;;
            # resize <grow|shrink>: along whichever way the windows are tiled
            resize)
              layout=$(swaymsg -t get_tree |
                jq -r 'first(.. | objects | select(any(.nodes[]?; .focused))) | .layout')
              if [[ $layout == splitv ]]; then side=height; else side=width; fi
              swaymsg -q resize "$2" "$side" 50 px
              ;;
          esac
        '';
      };

      run = lib.getExe aerospace;

      # nixpkgs installs only the binary, and it looks for its images in /usr/share
      nwg-dock = pkgs.nwg-dock.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace tools.go --replace-fail '"/usr/share/"' "\"$out/share\""
        '';
        postInstall = (old.postInstall or "") + ''
          mkdir -p $out/share/nwg-dock
          cp -r images config/style.css $out/share/nwg-dock
        '';
      });
      # The same apps as Pantheon's dock. Rewritten at each login, so pins made
      # by right-clicking in the dock don't last.
      pins = map (app: lib.removeSuffix ".desktop" app.value)
        config.dconf.settings."io/elementary/dock".launchers.value;
      dock = pkgs.writeShellScript "sway-dock" ''
        mkdir -p "$HOME/.cache"
        printf '%s\n' ${lib.escapeShellArgs pins} > "$HOME/.cache/nwg-dock-pinned"
        exec ${lib.getExe nwg-dock} -x -i 40 -nows -lp start -c ${lib.getExe pkgs.fuzzel}
      '';

      powerMenu = pkgs.writeShellScript "sway-power-menu" ''
        exec swaynag -t warning -m 'Power' \
          -Z 'Lock' 'swaylock -f -c 000000' \
          -Z 'Log out' 'swaymsg exit' \
          -Z 'Suspend' 'systemctl suspend' \
          -Z 'Restart' 'systemctl reboot' \
          -Z 'Shut down' 'systemctl poweroff'
      '';
      wpctl = "${pkgs.wireplumber}/bin/wpctl";
      grim = lib.getExe pkgs.grim;
      shot = "$HOME/Pictures/Screenshots/$(date +%Y-%m-%d_%H-%M-%S).png";

      # alt-z/x/d/c are extra names for workspaces 1/2/3/6
      workspaceKeys =
        map (n: { key = toString n; number = n; }) (lib.range 1 9 ++ [ 0 ])
        ++ [
          { key = "z"; number = 1; }
          { key = "x"; number = 2; }
          { key = "d"; number = 3; }
          { key = "c"; number = 6; }
        ];
      workspaceBindings = lib.concatMapStrings
        ({ key, number }: ''
          bindsym $alt+${key} workspace number ${toString number}
          bindsym $alt+Shift+${key} move container to workspace number ${toString number}
        '')
        workspaceKeys;
    in
    {
      programs.waybar = {
        enable = true;
        settings.main = {
          position = "top";
          height = 30;
          spacing = 12;
          modules-left = [ "custom/apps" "sway/workspaces" ];
          modules-center = [ "clock" ];
          modules-right = [ "tray" "pulseaudio" "custom/power" ];
          "custom/apps" = {
            format = "Applications";
            on-click = lib.getExe pkgs.fuzzel;
            tooltip = false;
          };
          clock = {
            format = "{:%a %b %e   %I:%M %p}";
            tooltip-format = "<tt>{calendar}</tt>";
          };
          tray.spacing = 10;
          pulseaudio = {
            format = "Volume {volume}%";
            format-muted = "Muted";
            on-click = lib.getExe pkgs.pavucontrol;
          };
          "custom/power" = {
            format = "Power";
            on-click = "${powerMenu}";
            tooltip = false;
          };
        };
        style = ''
          * { font-family: Inter; font-size: 13px; border: none; border-radius: 0; min-height: 0; }
          window#waybar { background: rgba(20, 20, 20, 0.85); color: #fafafa; }
          #custom-apps, #custom-power { padding: 0 12px; }
          #workspaces button { padding: 0 9px; color: #bbbbbb; }
          #workspaces button.focused { background: rgba(255, 255, 255, 0.18); color: #ffffff; }
          #workspaces button.urgent { background: #c6262e; color: #ffffff; }
        '';
      };

      xdg.configFile."nwg-dock/style.css".text = ''
        window { background: rgba(245, 245, 245, 0.85); border-radius: 12px 12px 0 0; }
        #box { padding: 4px; }
        button, image { background: none; border: none; box-shadow: none; }
        button { padding: 4px; margin: 0 2px; }
        button:hover { background: rgba(0, 0, 0, 0.10); border-radius: 8px; }
      '';

      xdg.configFile."sway/config".text = ''
        set $alt Mod1
        set $cmd Mod4

        input type:keyboard xkb_options ${osConfig.services.xserver.xkb.options}
        input type:pointer natural_scroll enabled
        input type:touchpad natural_scroll enabled

        # AeroSpace's accordion is closest to tabs. Its 10px gaps apply between
        # windows and at screen edges, which "inner" alone does in Sway.
        workspace_layout tabbed
        default_orientation auto
        gaps inner 10
        gaps outer 0
        default_border pixel 2
        focus_follows_mouse no
        focus_wrapping no
        mouse_warping none
        floating_modifier $cmd normal

        # Layout
        bindsym $alt+slash layout toggle split
        bindsym $alt+comma layout toggle tabbed stacking

        # Join, focus, move, resize
        bindsym $alt+Shift+h exec ${run} join left
        bindsym $alt+Shift+j exec ${run} join down
        bindsym $alt+Shift+k exec ${run} join up
        bindsym $alt+Shift+l exec ${run} join right
        bindsym $alt+h focus left
        bindsym $alt+j focus down
        bindsym $alt+k focus up
        bindsym $alt+l focus right
        bindsym $alt+Left move left
        bindsym $alt+Down move down
        bindsym $alt+Up move up
        bindsym $alt+Right move right
        bindsym $alt+minus exec ${run} resize shrink
        bindsym $alt+equal exec ${run} resize grow

        # Workspaces
        ${workspaceBindings}
        # macOS's hide (cmd-h) and recent window (cmd-tab)
        bindsym $cmd+h move scratchpad
        bindsym $cmd+Shift+h scratchpad show, floating disable
        exec ${pkgs.swayr}/bin/swayrd
        bindsym $cmd+Tab exec ${pkgs.swayr}/bin/swayr switch-to-urgent-or-lru-window

        # What macOS would otherwise provide
        bindsym $alt+t exec ${lib.getExe pkgs.ghostty} +new-window
        bindsym $cmd+space exec ${lib.getExe pkgs.fuzzel}
        bindsym $alt+Shift+q kill
        bindsym $alt+Shift+f fullscreen toggle
        bindsym $alt+Shift+space floating toggle
        bindsym $alt+Shift+r reload
        bindsym $alt+Shift+e exec swaynag -t warning -m 'Log out of Sway?' -B 'Log out' 'swaymsg exit'
        bindsym $cmd+Ctrl+q exec swaylock -f -c 000000
        bindsym $cmd+Shift+3 exec mkdir -p $HOME/Pictures/Screenshots && ${grim} "${shot}"
        bindsym $cmd+Shift+4 exec mkdir -p $HOME/Pictures/Screenshots && ${grim} -g "$(${lib.getExe pkgs.slurp})" "${shot}"
        bindsym --locked XF86AudioRaiseVolume exec ${wpctl} set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+
        bindsym --locked XF86AudioLowerVolume exec ${wpctl} set-volume @DEFAULT_AUDIO_SINK@ 5%-
        bindsym --locked XF86AudioMute exec ${wpctl} set-mute @DEFAULT_AUDIO_SINK@ toggle

        # Notifications
        exec ${lib.getExe pkgs.mako} --default-timeout 5000

        # Top bar and dock
        exec ${lib.getExe config.programs.waybar.package}
        exec ${pkgs.networkmanagerapplet}/bin/nm-applet --indicator
        exec ${dock}

        include /etc/sway/config.d/*
      '';
    };
}
