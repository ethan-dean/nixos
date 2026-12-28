{ inputs, ... }:

let
  # Shared by NixOS and nix-darwin hosts
  claudeCode = { pkgs, ... }: {
    nixpkgs.overlays = [ inputs.pkg-claude-code.overlays.default ];

    environment.systemPackages = [ pkgs.claude-code ];
  };
in
{
  flake.modules.nixos.claude-code = claudeCode;
  flake.modules.darwin.claude-code = claudeCode;
}
