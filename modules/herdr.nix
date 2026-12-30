{ config, inputs, ... }:

let
  # Shared by NixOS and nix-darwin hosts (Apple Silicon only on macOS)
  herdr = { pkgs, ... }: {
    # herdr-core is already what the app runs. Installing it puts "hc" on the path,
    # where Herdr's phone app looks for it over SSH
    environment.systemPackages = [ pkgs.herdr-desktop pkgs.herdr-core ];
    home-manager.sharedModules = [ config.flake.modules.homeManager.herdr ];
  };
in
{
  # Only the hand-edited files: the repo's mods and themes are copies of ones
  # Herdr ships and updates itself. Being read-only, these can't be changed from
  # Herdr's own settings; edit them in the dotfiles repo.
  #
  # "force", because Herdr writes default files whenever these are missing, such
  # as after a rollback, and Home Manager would otherwise stop with an error.
  flake.modules.homeManager.herdr = {
    xdg.configFile = {
      "herdr-app/keys.json" = {
        source = "${inputs.dotfiles}/herdr-app/keys.json";
        force = true;
      };
      "herdr-app/settings.json" = {
        source = "${inputs.dotfiles}/herdr-app/settings.json";
        force = true;
      };
      "herdr-app/layouts/main-recent.json" = {
        source = "${inputs.dotfiles}/herdr-app/layouts/main-recent.json";
        force = true;
      };
      "herdr-app/mods/space-switcher/main.js" = {
        source = "${inputs.dotfiles}/herdr-app/mods/space-switcher/main.js";
        force = true;
      };
      "herdr-app/mods/space-switcher/mod.json" = {
        source = "${inputs.dotfiles}/herdr-app/mods/space-switcher/mod.json";
        force = true;
      };
    };
  };

  flake.modules.nixos.herdr = herdr;
  flake.modules.darwin.herdr = herdr;
}
