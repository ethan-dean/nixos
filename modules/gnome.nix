{ ... }:

{
  flake.modules.nixos.gnome = { pkgs, ... }: {
    services.displayManager.gdm.enable = true;
    services.desktopManager.gnome.enable = true;
    environment.gnome.excludePackages = with pkgs; [
      epiphany # Removes GNOME Web
    ];
    environment.systemPackages = with pkgs; [
      gnomeExtensions.rounded-window-corners-reborn
    ];
    programs.dconf.enable = true;
    programs.dconf.profiles.user.databases = [
      {
        settings = {
          "org/gnome/shell" = {
            disable-user-extensions = false;
            enabled-extensions = [
              pkgs.gnomeExtensions.rounded-window-corners-reborn.extensionUuid
            ];
          };
        };
      }
    ];
  };
}
