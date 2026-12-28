{ ... }:

let
  # Shared by NixOS and nix-darwin hosts
  spotify = { pkgs, ... }: {
    environment.systemPackages = [ pkgs.spotify ];
  };
in
{
  flake.modules.nixos.spotify = spotify;
  flake.modules.darwin.spotify = spotify;
}
