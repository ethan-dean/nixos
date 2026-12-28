{ ... }:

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
  };
}
