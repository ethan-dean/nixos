{ config, ... }:

{
  flake.modules.nixos.pantheon = { pkgs, ... }: {
    services.xserver.enable = true;
    services.desktopManager.pantheon.enable = true;
    environment.pantheon.excludePackages = with pkgs; [
      epiphany # Removes GNOME Web
      pantheon.elementary-calculator
      pantheon.elementary-calendar
      pantheon.elementary-mail
      pantheon.elementary-maps
      pantheon.elementary-music
      pantheon.elementary-tasks
    ];
    services.xserver.excludePackages = [ pkgs.xterm ];
    programs.dconf.enable = true;

    fonts.packages = with pkgs; [
      inter
      noto-fonts
      noto-fonts-color-emoji
      jetbrains-mono
    ];

    home-manager.sharedModules = [
      config.flake.modules.homeManager.pantheon
    ];
  };

  # Pin elementary's own themes so values left in the user's dconf database by
  # another desktop can't point at themes that aren't installed
  flake.modules.homeManager.pantheon = {
    dconf.settings."org/gnome/desktop/interface" = {
      cursor-theme = "elementary";
      icon-theme = "elementary";
    };

    # Apps pinned to the dock, in order
    dconf.settings."io/elementary/dock".launchers = [
      "io.elementary.files.desktop"
      "ardia.desktop"
      "com.mitchellh.ghostty.desktop"
      "spotify.desktop"
      "herdr-app.desktop"
    ];
  };
}
