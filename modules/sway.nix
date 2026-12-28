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

  flake.modules.homeManager.sway = { pkgs, lib, osConfig, ... }:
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

      # A script, because Sway strips the quotes from an inline command
      clock = pkgs.writeShellScript "sway-clock" ''
        while date '+%a %b %-d  %-I:%M %p'; do sleep 5; done
      '';
      run = lib.getExe aerospace;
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

        bar {
          position top
          status_command ${clock}
        }

        include /etc/sway/config.d/*
      '';
    };
}
