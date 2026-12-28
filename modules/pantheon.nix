{ config, ... }:

{
  flake.modules.nixos.pantheon = { pkgs, ... }: {
    services.xserver.enable = true;
    services.desktopManager.pantheon.enable = true;
    environment.pantheon.excludePackages = with pkgs; [
      epiphany # Removes GNOME Web
    ];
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
  };
}
