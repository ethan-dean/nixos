{ ... }:

{
  flake.modules.nixos.gnome = { pkgs, ... }: {
    services.displayManager.gdm.enable = true;
    services.desktopManager.gnome.enable = true;
    environment.gnome.excludePackages = with pkgs; [
      epiphany # Removes GNOME Web
    ];

    programs.dconf.enable = true;
  };
}
