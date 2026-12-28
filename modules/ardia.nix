{ inputs, ... }:

{
  # Upstream's flake only packages Linux
  flake.modules.nixos.ardia = { pkgs, ... }: {
    environment.systemPackages = [
      inputs.pkg-ardia.packages.${pkgs.stdenv.hostPlatform.system}.default
    ];
  };
}
