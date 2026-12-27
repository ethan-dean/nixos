{ ... }:

{
  flake.modules.nixos.pantheon = { pkgs, ... }: {
    services.xserver.enable = true;
    services.desktopManager.pantheon.enable = true;
    programs.dconf.enable = true;

    fonts.packages = with pkgs; [
      inter
      noto-fonts
      noto-fonts-color-emoji
      jetbrains-mono
    ];
  };
}
