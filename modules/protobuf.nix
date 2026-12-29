{ ... }:

let
  # Shared by NixOS and nix-darwin hosts
  protobuf = { pkgs, ... }: {
    environment.systemPackages = [ pkgs.protobuf ];
  };
in
{
  flake.modules.nixos.protobuf = protobuf;
  flake.modules.darwin.protobuf = protobuf;
}
