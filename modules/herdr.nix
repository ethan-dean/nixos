{ ... }:

let
  # Shared by NixOS and nix-darwin hosts (Apple Silicon only on macOS)
  herdr = { pkgs, ... }: {
    environment.systemPackages = [ pkgs.herdr-desktop ];
  };
in
{
  flake.modules.nixos.herdr = herdr;
  flake.modules.darwin.herdr = herdr;
}
