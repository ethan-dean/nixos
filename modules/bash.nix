{ config, inputs, ... }:

let
  # Shared by NixOS and nix-darwin hosts
  bash = {
    home-manager.sharedModules = [ config.flake.modules.homeManager.bash ];
  };
in
{
  # The settings themselves live in the dotfiles repo's bash/ directory; new
  # files there only need a line in its main.sh
  flake.modules.homeManager.bash = { config, ... }: {
    programs.bash = {
      enable = true;
      initExtra = ''
        source "${config.xdg.configHome}/bash/main.sh"
      '';
    };

    xdg.configFile."bash".source = "${inputs.dotfiles}/bash";
  };

  flake.modules.nixos.bash = bash;
  flake.modules.darwin.bash = bash;
}
