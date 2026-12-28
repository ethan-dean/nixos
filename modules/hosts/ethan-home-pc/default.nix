{ config, inputs, ... }:

{
  flake.nixosConfigurations.ethan-home-pc = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      # Shared modules
      config.flake.modules.nixos.base
      config.flake.modules.nixos.audio
      config.flake.modules.nixos.pantheon
      config.flake.modules.nixos.input
      config.flake.modules.nixos.home-manager
      config.flake.modules.nixos.user-deane
      config.flake.modules.nixos.ardia
      config.flake.modules.nixos.spotify
      config.flake.modules.nixos.claude-code
      config.flake.modules.nixos.ghostty
      config.flake.modules.nixos.herdr
      config.flake.modules.nixos.python
      config.flake.modules.nixos.rebuild
      config.flake.modules.nixos.auto-upgrade

      # Host-specific configuration
      ./_hardware-configuration.nix
      ./_hardware-extras.nix
      {
        networking.hostName = "ethan-home-pc";

        boot.loader.grub = {
          enable = true;
          device = "/dev/sdb";
          useOSProber = true;
        };

        system.stateVersion = "26.11";
      }
    ];
  };
}
