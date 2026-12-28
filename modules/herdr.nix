{ config, inputs, ... }:

let
  # Shared by NixOS and nix-darwin hosts (Apple Silicon only on macOS)
  herdr = { pkgs, ... }: {
    environment.systemPackages = [ pkgs.herdr-desktop ];
    home-manager.sharedModules = [ config.flake.modules.homeManager.herdr ];
  };
in
{
  # Only the hand-edited files: the repo's mods and themes are copies of ones
  # Herdr ships and updates itself. Being read-only, these can't be changed from
  # Herdr's own settings; edit them in the dotfiles repo.
  flake.modules.homeManager.herdr = {
    xdg.configFile = {
      "herdr-app/keys.json".source = "${inputs.dotfiles}/herdr-app/keys.json";
      "herdr-app/settings.json".source = "${inputs.dotfiles}/herdr-app/settings.json";
    };
  };

  flake.modules.nixos.herdr = herdr;
  flake.modules.darwin.herdr = herdr;
}
