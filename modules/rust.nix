{ ... }:

let
  # Shared by NixOS and nix-darwin hosts
  rust = { lib, pkgs, ... }: {
    environment.systemPackages = with pkgs;
      [
        cargo
        rustc
        clippy
        rustfmt
        rust-analyzer
        pkg-config
      ]
      # The linker. macOS uses the one from Apple's command line tools
      ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [ gcc ];
  };
in
{
  flake.modules.nixos.rust = rust;
  flake.modules.darwin.rust = rust;
}
