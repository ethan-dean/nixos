{ config, ... }:

{
  # A second login session next to the desktop, standing in for AeroSpace.
  # Keybinds follow aerospace/aerospace.toml in the dotfiles repo: its alt is
  # $alt here, and macOS's cmd is $cmd.
  flake.modules.nixos.sway = { pkgs, ... }: {
    programs.sway = {
      enable = true;
      # Sway with a few effects added; plain Sway can't round window corners
      package = pkgs.swayfx;
      wrapperFeatures.gtk = true;
    };

    # The icons in the menu bar
    fonts.packages = [ pkgs.nerd-fonts.symbols-only ];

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

      # The menu under the power icon at the left of the bar
      confirm = question: button: command:
        "swaynag -t warning -m '${question}' -Z '${button}' '${command}'";
      systemMenu = [
        { id = "suspend"; label = "Sleep"; action = "systemctl suspend"; }
        { id = "reboot"; label = "Restart…"; action = confirm "Restart now?" "Restart" "systemctl reboot"; }
        { id = "poweroff"; label = "Shut Down…"; action = confirm "Shut down now?" "Shut Down" "systemctl poweroff"; }
        null
        { id = "lock"; label = "Lock Screen"; action = "swaylock -f -c 000000"; }
        { id = "logout"; label = "Log Out…"; action = confirm "Log out now?" "Log Out" "swaymsg exit"; }
      ];
      menuItem = index: item: ''
        <child>
          ${if item == null
            then ''<object class="GtkSeparatorMenuItem" id="separator${toString index}"/>''
            else ''<object class="GtkMenuItem" id="${item.id}"><property name="label">${item.label}</property></object>''}
        </child>
      '';
      swaync = pkgs.swaynotificationcenter;
      swaync-client = "${swaync}/bin/swaync-client";

      systemMenuFile = pkgs.writeText "system-menu.xml" ''
        <?xml version="1.0" encoding="UTF-8"?>
        <interface>
          <object class="GtkMenu" id="menu">
            ${lib.concatStrings (lib.imap0 menuItem systemMenu)}
          </object>
        </interface>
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
      # Laid out like the macOS menu bar. Apps keep their own menus in their
      # windows, so only the focused app's name is shown.
      programs.waybar = {
        enable = true;
        settings.main = {
          position = "top";
          height = 28;
          spacing = 4;
          modules-left = [ "custom/system" "sway/window" ];
          modules-right = [ "sway/workspaces" "tray" "network" "pulseaudio" "custom/notifications" "custom/search" "clock" ];
          "custom/system" = {
            format = "󰐥";
            tooltip = false;
            menu = "on-click";
            menu-file = "${systemMenuFile}";
            menu-actions = lib.listToAttrs (map
              (item: lib.nameValuePair item.id item.action)
              (lib.filter (item: item != null) systemMenu));
          };
          "sway/window" = {
            format = "{app_id}";
            tooltip = false;
            rewrite = {
              "com\\.mitchellh\\.ghostty" = "Ghostty";
              "io\\.elementary\\.files" = "Files";
              "herdr-app" = "Herdr";
              "ardia" = "Ardia";
              "[Ss]potify" = "Spotify";
            };
          };
          tray = {
            icon-size = 16;
            spacing = 12;
          };
          network = {
            format-wifi = "{icon}";
            format-ethernet = "󰈀";
            format-disconnected = "󰖪";
            format-icons = [ "󰤟" "󰤢" "󰤥" "󰤨" ];
            tooltip-format-wifi = "{essid} ({signalStrength}%)";
            tooltip-format = "{ifname}";
            on-click = lib.getExe pkgs.networkmanager_dmenu;
          };
          "custom/notifications" = {
            format = "{icon}";
            format-icons = {
              none = "󰂜";
              notification = "󰂚";
              dnd-none = "󰪑";
              dnd-notification = "󰂛";
            };
            return-type = "json";
            exec = "${swaync-client} -swb";
            on-click = "${swaync-client} -t -sw";
            on-click-right = "${swaync-client} -d -sw";
            tooltip = false;
            escape = true;
          };
          pulseaudio = {
            format = "{icon}";
            format-muted = "󰝟";
            format-icons.default = [ "󰕿" "󰖀" "󰕾" ];
            tooltip-format = "Volume {volume}%";
            on-click = lib.getExe pkgs.pavucontrol;
          };
          "custom/search" = {
            format = "";
            tooltip = false;
            on-click = lib.getExe pkgs.fuzzel;
          };
          clock = {
            format = "{:%a %b %e  %I:%M %p}";
            tooltip-format = "<tt>{calendar}</tt>";
          };
        };
        style = ''
          * { font-family: Inter, "Symbols Nerd Font"; font-size: 13px; border: none; border-radius: 0; min-height: 0; }
          window#waybar { background: rgba(246, 246, 246, 0.82); color: #1d1d1f; }
          #custom-system { font-size: 16px; padding: 0 12px; margin-left: 6px; }
          #window { font-weight: 700; padding: 0 8px; }
          #workspaces { margin-right: 10px; }
          #workspaces button { padding: 0 6px; margin: 4px 1px; border-radius: 5px; color: #6e6e73; }
          #workspaces button.focused { background: rgba(0, 0, 0, 0.12); color: #1d1d1f; }
          #workspaces button.urgent { background: #ff3b30; color: #ffffff; }
          #tray, #network, #pulseaudio, #custom-notifications, #custom-search { padding: 0 8px; }
          #custom-system, #network, #pulseaudio, #custom-notifications { font-size: 16px; }
          #clock { font-weight: 500; padding: 0 14px 0 8px; }
          menu { background: #f6f6f6; color: #1d1d1f; border: 1px solid #d1d1d6; border-radius: 8px; padding: 5px; }
          menuitem { padding: 4px 24px 4px 10px; border-radius: 5px; }
          menuitem:hover { background: #007aff; color: #ffffff; }
          separator { background: #d1d1d6; min-height: 1px; margin: 4px 8px; }
        '';
      };

      # The network icon opens a list of networks in the launcher
      xdg.configFile."networkmanager-dmenu/config.ini".text = ''
        [dmenu]
        dmenu_command = ${lib.getExe pkgs.fuzzel} --dmenu

        [dmenu_passphrase]
        obscure = True
      '';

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
        corner_radius 12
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

        # Notifications, and the panel that keeps them
        exec ${swaync}/bin/swaync

        # Top bar and dock
        exec ${lib.getExe config.programs.waybar.package}
        exec ${dock}

        include /etc/sway/config.d/*
      '';
    };
}
