{ ... }:

let
  # Shared by NixOS and nix-darwin hosts
  nats = { pkgs, ... }: {
    # No service: tests start their own temporary servers
    environment.systemPackages = [ pkgs.nats-server pkgs.natscli ];
  };
in
{
  flake.modules.nixos.nats = nats;
  flake.modules.darwin.nats = nats;
}
