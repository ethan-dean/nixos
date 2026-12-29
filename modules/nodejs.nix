{ ... }:

let
  # Shared by NixOS and nix-darwin hosts
  nodejs = { pkgs, ... }: {
    environment.systemPackages = [ pkgs.nodejs ];
  };
in
{
  flake.modules.nixos.nodejs = nodejs;
  flake.modules.darwin.nodejs = nodejs;
}
