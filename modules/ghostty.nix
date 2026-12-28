{ config, inputs, ... }:

let
  dotfiles = config.flake.modules.homeManager.ghostty;
in
{
  flake.modules.homeManager.ghostty = {
    xdg.configFile = {
      "ghostty/config".source = "${inputs.dotfiles}/ghostty/config";
      "ghostty/shaders".source = "${inputs.dotfiles}/ghostty/shaders";
    };
  };

  flake.modules.nixos.ghostty = { pkgs, ... }: {
    environment.systemPackages = [ pkgs.ghostty ];
    home-manager.sharedModules = [ dotfiles ];
  };

  # nixpkgs only builds Ghostty from source on Linux
  flake.modules.darwin.ghostty = { pkgs, ... }: {
    environment.systemPackages = [ pkgs.ghostty-bin ];
    home-manager.sharedModules = [ dotfiles ];
  };
}
