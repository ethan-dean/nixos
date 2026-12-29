{ ... }:

let
  # Shared by NixOS and nix-darwin hosts
  postgresql = { pkgs, ... }: {
    # No service: tests start their own temporary servers
    environment.systemPackages = [ pkgs.postgresql_17 pkgs.sqlx-cli ];
  };
in
{
  flake.modules.nixos.postgresql = postgresql;
  flake.modules.darwin.postgresql = postgresql;
}
