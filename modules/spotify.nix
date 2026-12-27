{ ... }:

{
  flake.modules.nixos.spotify = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      spotify
    ];
  };

  flake.modules.darwin.spotify = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      spotify
    ];
  };
}
