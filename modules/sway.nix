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

    # The cursor theme set below
    environment.systemPackages = [ pkgs.pantheon.elementary-icon-theme ];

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

      # nixpkgs installs only the binary, and it looks for its images in /usr/share.
      # Also let "-l" choose the layer even with "-x": the dock has to be below the
      # menu bar's layer, or it takes its space first and cuts the bar short.
      nwg-dock = pkgs.nwg-dock.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace main.go --replace-fail '*layer = "top"' ""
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
        exec ${lib.getExe nwg-dock} -p left -x -l bottom -i 40 -nows -lp start -c ${launcher} ${lib.optionalString (config.sway.dockOutput != null) "-o ${config.sway.dockOutput}"}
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
      # Every way of opening the launcher goes through this
      launcher = pkgs.writeShellScript "launcher" ''
        exec ${lib.getExe pkgs.rofi} -show drun
      '';

    in
    {
      # Which monitor the dock goes on; hosts set this
      imports = [
        {
          options.sway.dockOutput = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
          };
        }
      ];

      # Laid out like the macOS menu bar
      programs.waybar = {
        enable = true;
        settings.main = {
          position = "top";
          layer = "top";
          height = 28;
          spacing = 4;
          modules-left = [ "custom/system" "memory" ];
          modules-right = [ "sway/workspaces" "tray" "network" "pulseaudio" "custom/notifications" "clock" ];
          "custom/system" = {
            format = "󰐥";
            tooltip = false;
            menu = "on-click";
            menu-file = "${systemMenuFile}";
            menu-actions = lib.listToAttrs (map
              (item: lib.nameValuePair item.id item.action)
              (lib.filter (item: item != null) systemMenu));
          };
          # One bar, so list the other monitor's workspaces on it too
          "sway/workspaces".all-outputs = true;
          memory = {
            interval = 5;
            format = "󰍛  {used:0.1f} / {total:0.1f} GB";
            tooltip-format = "{percentage}% of memory used";
          };
          tray = {
            icon-size = 16;
            spacing = 12;
            # It runs only to answer password prompts; the bar has its own icon
            ignore-list = [ "nm-applet" ];
          };
          network = {
            format-wifi = "{icon}";
            format-ethernet = "󰈀";
            format-disconnected = "󰖪";
            format-icons = [ "󰤟" "󰤢" "󰤥" "󰤨" ];
            tooltip-format-wifi = "{essid} ({signalStrength}%)";
            tooltip-format = "{ifname}";
            on-click = "io.elementary.settings settings://network";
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
          clock = {
            format = "{:%a %b %e  %I:%M %p}";
            tooltip-format = "<tt>{calendar}</tt>";
          };
        };
        style = ''
          * { font-family: Inter, "Symbols Nerd Font"; font-size: 13px; border: none; border-radius: 0; min-height: 0; }
          window#waybar { background: rgba(246, 246, 246, 0.35); color: #1d1d1f; }
          #custom-system { font-size: 16px; padding: 0 12px; margin-left: 6px; }
          #workspaces { margin-right: 10px; }
          #workspaces button { padding: 0 6px; margin: 4px 1px; border-radius: 5px; color: #6e6e73; }
          #workspaces button.focused { background: rgba(0, 0, 0, 0.12); color: #1d1d1f; }
          #workspaces button.urgent { background: #ff3b30; color: #ffffff; }
          #memory, #tray, #network, #pulseaudio, #custom-notifications { padding: 0 8px; }
          #custom-system, #network, #pulseaudio, #custom-notifications { font-size: 16px; }
          #clock { font-weight: 500; padding: 0 14px 0 8px; }
          menu { background: #f6f6f6; color: #1d1d1f; border: 1px solid #d1d1d6; border-radius: 8px; padding: 5px; }
          menuitem { padding: 4px 24px 4px 10px; border-radius: 5px; }
          menuitem:hover { background: #007aff; color: #ffffff; }
          separator { background: #d1d1d6; min-height: 1px; margin: 4px 8px; }
        '';
      };

      # The launcher, styled after Spotlight
      xdg.configFile."rofi/config.rasi".text = ''
        configuration {
          show-icons: true;
          icon-theme: "elementary";
          drun-display-format: "{name}";
          display-drun: "";
          matching: "fuzzy";
          sort: true;
        }
        /* Start from a blank theme, not rofi's built-in one */
        @theme "/dev/null"
        * { font: "Inter 13"; background-color: transparent; text-color: #1d1d1f; margin: 0; padding: 0; spacing: 0; }
        /* Covers the whole monitor, so the blur takes in the bar and dock too.
           The empty buttons center the panel and close it when clicked. */
        window { fullscreen: true; background-color: rgba(0, 0, 0, 0.12); }
        mainbox { orientation: horizontal; children: [ button-left, column, button-right ]; }
        column { orientation: vertical; expand: false; width: 620px; children: [ button-top, panel, button-bottom ]; }
        panel { orientation: vertical; expand: false; children: [ inputbar, listview ];
                background-color: rgba(246, 246, 246, 0.80); border-radius: 16px;
                border: 1px; border-color: rgba(0, 0, 0, 0.12); }
        button-left, button-right, button-top, button-bottom {
          /* Rofi reads a string up to the last quote on its line: one per line */
          str: " ";
          action: "kb-cancel";
        }
        button-left, button-right, button-bottom { expand: true; }
        button-top { expand: false; padding: 90px 0; }
        inputbar { children: [ entry ]; padding: 18px 22px; }
        entry {
          font: "Inter 18";
          placeholder: "Search";
          placeholder-color: #8e8e93;
          text-color: #1d1d1f;
          cursor-color: #1d1d1f;
          cursor-width: 2px;
        }
        listview { lines: 7; expand: false; fixed-height: true; dynamic: false; padding: 0 10px 10px 10px; scrollbar: false; }
        element { padding: 9px 12px; spacing: 12px; border-radius: 9px; children: [ element-icon, element-text ]; }
        element selected { background-color: #007aff; }
        element-icon { size: 28px; }
        element-text { vertical-align: 0.5; text-color: inherit; }
        element selected { text-color: #ffffff; }
      '';

      xdg.configFile."nwg-dock/style.css".text = ''
        window { background: rgba(245, 245, 245, 0.85); border-radius: 0 12px 12px 0; }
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

        # Without a theme, Sway draws the old X11 cursors, such as a drawing of a
        # hand over anything clickable
        seat * xcursor_theme elementary 24

        # Windows tile side by side; alt-comma switches to tabs, standing in for
        # AeroSpace's accordion. Its 10px gaps apply between windows and at screen
        # edges, which "inner" alone does in Sway.
        default_orientation auto
        gaps inner 10
        gaps outer 0
        default_border none
        default_floating_border none
        corner_radius 12

        # Tabs: light, like the menu bar and dock
        font pango:Inter 10
        title_align center
        titlebar_border_thickness 0
        titlebar_padding 12 7
        titlebar_separator disable
        # class                 border  background text    indicator child_border
        client.focused          #ffffff #ffffff    #1d1d1f #ffffff   #ffffff
        client.focused_inactive #ececef #ececef    #1d1d1f #ececef   #ececef
        client.focused_tab_title #ececef #ececef   #1d1d1f
        client.unfocused        #d4d4d9 #d4d4d9    #6e6e73 #d4d4d9   #d4d4d9
        client.urgent           #ff3b30 #ff3b30    #ffffff #ff3b30   #ff3b30
        # Frosted glass, so the see-through menu bar stays readable
        layer_effects "waybar" blur enable
        layer_effects "rofi" blur enable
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
        bindsym $cmd+space exec ${launcher}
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

        # Asks for Wi-Fi passwords; without "--indicator" it adds no icon
        exec ${pkgs.networkmanagerapplet}/bin/nm-applet

        # Top bar and dock
        exec ${lib.getExe config.programs.waybar.package}
        exec ${dock}

        include /etc/sway/config.d/*
      '';
    };
}
