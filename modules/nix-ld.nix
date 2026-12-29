{ ... }:

{
  # Lets prebuilt Linux binaries that aren't in nixpkgs run, such as Hive Router
  flake.modules.nixos.nix-ld = {
    programs.nix-ld.enable = true;
  };
}
