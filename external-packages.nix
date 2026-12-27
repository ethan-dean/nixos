{ pkgs, inputs, ... }:

{
  environment.systemPackages = [
    inputs.pkg-helium.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
}

