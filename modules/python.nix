{ ... }:

let
  # Shared by NixOS and nix-darwin hosts
  python = { pkgs, ... }: {
    environment.systemPackages = [ pkgs.python3 ];
  };
in
{
  flake.modules.nixos.python = python;
  flake.modules.darwin.python = python;
}
