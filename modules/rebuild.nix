{ ... }:

{
  flake.modules.nixos.rebuild = { pkgs, ... }: {
    environment.systemPackages = [
      (pkgs.writeShellScriptBin "rebuild" ''
        exec /etc/nixos/rebuild.sh "$@"
      '')
    ];
  };
}
