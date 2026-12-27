{ config, ... }:

{
  flake.modules.nixos.xfce = { pkgs, ... }:
    let
      whitesurGtk = pkgs.whitesur-gtk-theme.override {
        colorVariants = [ "light" ];
      };
    in
    {
      services.xserver = {
        enable = true;

        displayManager.lightdm = {
          enable = true;
          greeters.gtk = {
            enable = true;
            theme = {
              name = "WhiteSur-Light";
              package = whitesurGtk;
            };
            iconTheme = {
              name = "WhiteSur";
              package = pkgs.whitesur-icon-theme;
            };
            cursorTheme = {
              name = "WhiteSur-cursors";
              package = pkgs.whitesur-cursors;
              size = 24;
            };
            extraConfig = ''
              font-name = Inter 10
            '';
          };
        };

        desktopManager.xfce.enable = true;
      };

      # Keep dconf enabled for GTK/app compatibility
      programs.dconf.enable = true;

      fonts.packages = with pkgs; [
        inter
        noto-fonts
        noto-fonts-color-emoji
        jetbrains-mono
      ];

      environment.systemPackages = with pkgs; [
        whitesurGtk
        whitesur-icon-theme
        whitesur-cursors

        # Xfce panels, dock, notifications, and utilities
        xfce4-docklike-plugin
        xfce4-whiskermenu-plugin
        xfce4-pulseaudio-plugin
        xfce4-power-manager
        xfce4-screenshooter
        xfce4-notifyd
        networkmanagerapplet

        # Compositor for rounded corners and blur
        picom
      ];

      home-manager.sharedModules = [
        config.flake.modules.homeManager.xfce
      ];
    };

  flake.modules.homeManager.xfce = { pkgs, ... }:
    let
      whitesurGtk = pkgs.whitesur-gtk-theme.override {
        colorVariants = [ "light" ];
      };
    in
    {
      gtk = {
        enable = true;
        theme = {
          name = "WhiteSur-Light";
          package = whitesurGtk;
        };
        iconTheme = {
          name = "WhiteSur";
          package = pkgs.whitesur-icon-theme;
        };
        cursorTheme = {
          name = "WhiteSur-cursors";
          package = pkgs.whitesur-cursors;
          size = 24;
        };
        font = {
          name = "Inter";
          size = 10;
        };
        gtk3.extraConfig.gtk-application-prefer-dark-theme = false;
        gtk4.extraConfig.gtk-application-prefer-dark-theme = false;
      };

      home.pointerCursor = {
        name = "WhiteSur-cursors";
        package = pkgs.whitesur-cursors;
        size = 24;
        gtk.enable = true;
        x11.enable = true;
      };

      # Picom compositor for macOS-style rounded corners, soft shadows, and blur
      services.picom = {
        enable = true;
        backend = "glx";
        vSync = true;
        fade = true;
        fadeDelta = 4;
        shadow = true;
        shadowOffsets = [ (-12) (-12) ];
        shadowOpacity = 0.25;
        shadowExclude = [
          "name = 'Notification'"
          "class_g = 'Conky'"
          "class_g ?= 'Notify-osd'"
          "class_g = 'Xfce4-panel'"
          "window_type = 'dock'"
          "window_type = 'desktop'"
          "_GTK_FRAME_EXTENTS@:c"
        ];
        settings = {
          corner-radius = 12;
          rounded-corners-exclude = [
            "window_type = 'dock'"
            "window_type = 'desktop'"
            "class_g = 'Xfce4-panel'"
          ];
          blur = {
            method = "dual_kawase";
            strength = 5;
            background = true;
            background-frame = false;
            background-fixed = false;
          };
          blur-background-exclude = [
            "window_type = 'desktop'"
            "_GTK_FRAME_EXTENTS@:c"
          ];
          detect-rounded-corners = true;
          detect-client-opacity = true;
          use-damage = true;
        };
      };

      xfconf = {
        enable = true;
        settings = {
          xsettings = {
            "Net/ThemeName" = "WhiteSur-Light";
            "Net/IconThemeName" = "WhiteSur";
            "Gtk/CursorThemeName" = "WhiteSur-cursors";
            "Gtk/CursorThemeSize" = 24;
            "Gtk/FontName" = "Inter 10";
            "Gtk/MonospaceFontName" = "JetBrains Mono 10";
            "Gtk/DecorationLayout" = "close,minimize,maximize:";
            "Xft/Antialias" = 1;
            "Xft/Hinting" = 1;
            "Xft/HintStyle" = "hintslight";
            "Xft/RGBA" = "rgb";
          };

          xfwm4 = {
            "general/theme" = "WhiteSur-Light";
            "general/title_font" = "Inter Bold 10";
            "general/title_alignment" = "center";
            "general/button_layout" = "CHM|";
            "general/use_compositing" = false; # Handled by picom
            "general/focus_new" = true;
            "general/raise_on_focus" = false;
            "general/workspace_count" = 4;
          };

          xfce4-panel = {
            "panels" = [ 1 2 ];
            "configver" = 2;

            # Top macOS-style menu bar (translucent frosted light bar)
            "panels/panel-1/position" = "p=6;x=0;y=0";
            "panels/panel-1/mode" = 0;
            "panels/panel-1/length" = 100;
            "panels/panel-1/size" = 26;
            "panels/panel-1/position-locked" = true;
            "panels/panel-1/autohide-behavior" = 0;
            "panels/panel-1/background-style" = 1;
            "panels/panel-1/background-rgba" = [ 0.96 0.96 0.97 0.78 ];
            "panels/panel-1/plugin-ids" = [ 1 2 3 4 5 6 ];

            # Left app bar (docklike, vertical, frosted light)
            "panels/panel-2/position" = "p=7;x=0;y=0";
            "panels/panel-2/mode" = 1;
            "panels/panel-2/length" = 1;
            "panels/panel-2/length-adjust" = true;
            "panels/panel-2/size" = 52;
            "panels/panel-2/position-locked" = true;
            "panels/panel-2/autohide-behavior" = 0;
            "panels/panel-2/background-style" = 1;
            "panels/panel-2/background-rgba" = [ 0.96 0.96 0.97 0.78 ];
            "panels/panel-2/plugin-ids" = [ 10 ];

            # Top panel plugins
            "plugins/plugin-1" = "whiskermenu";
            "plugins/plugin-1/button-title" = "";
            "plugins/plugin-1/button-icon" = "view-app-grid-symbolic";
            "plugins/plugin-1/show-button-title" = false;
            "plugins/plugin-1/show-button-icon" = true;

            "plugins/plugin-2" = "separator";
            "plugins/plugin-2/expand" = true;
            "plugins/plugin-2/style" = 0;

            "plugins/plugin-3" = "systray";
            "plugins/plugin-3/square-icons" = true;

            "plugins/plugin-4" = "pulseaudio";
            "plugins/plugin-5" = "power-manager-plugin";

            "plugins/plugin-6" = "clock";
            "plugins/plugin-6/digital-layout" = 3;
            "plugins/plugin-6/digital-time-format" = "%a %b %-d  %-I:%M %p";

            # Bottom dock plugin
            "plugins/plugin-10" = "docklike";
          };

          xfce4-desktop = {
            "desktop-icons/file-icons/show-filesystem" = false;
            "desktop-icons/file-icons/show-home" = false;
            "desktop-icons/file-icons/show-trash" = false;
          };

          xfce4-notifyd = {
            "notify-location" = 2; # Top-right
            "expire-timeout" = 4;
          };

          xfce4-terminal = {
            "font-name" = "JetBrains Mono 11";
            "misc-menubar-default" = false;
            "misc-borders-default" = false;
          };
        };
      };
    };
}
