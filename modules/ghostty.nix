{ ... }:

{
  flake.modules.nixos.ghostty = { pkgs, ... }: {
    environment.systemPackages = [ pkgs.ghostty ];
  };

  # nixpkgs only builds Ghostty from source on Linux
  flake.modules.darwin.ghostty = { pkgs, ... }: {
    environment.systemPackages = [ pkgs.ghostty-bin ];
  };
}
