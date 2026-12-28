{ config, inputs, ... }:

let
  # Shared by NixOS and nix-darwin hosts. git itself comes from the base module.
  git = {
    home-manager.sharedModules = [ config.flake.modules.homeManager.git ];
  };
in
{
  flake.modules.homeManager.git = {
    xdg.configFile."git/ignore".source = "${inputs.dotfiles}/git/ignore";
  };

  flake.modules.nixos.git = git;
  flake.modules.darwin.git = git;
}
