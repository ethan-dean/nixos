{ config, inputs, ... }:

{
  flake.nixosConfigurations.ethan-home-pc = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      # Shared modules
      config.flake.modules.nixos.base
      config.flake.modules.nixos.audio
      config.flake.modules.nixos.pantheon
      config.flake.modules.nixos.sway
      config.flake.modules.nixos.input
      config.flake.modules.nixos.home-manager
      config.flake.modules.nixos.user-deane
      config.flake.modules.nixos.ardia
      config.flake.modules.nixos.spotify
      config.flake.modules.nixos.claude-code
      config.flake.modules.nixos.ghostty
      config.flake.modules.nixos.git
      config.flake.modules.nixos.bash
      config.flake.modules.nixos.herdr
      config.flake.modules.nixos.python
      config.flake.modules.nixos.rust
      config.flake.modules.nixos.nodejs
      config.flake.modules.nixos.protobuf
      config.flake.modules.nixos.postgresql
      config.flake.modules.nixos.nats
      config.flake.modules.nixos.nix-ld
      config.flake.modules.nixos.docker
      config.flake.modules.nixos.tailscale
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

        # Monitor layout for Sway, with AeroSpace's workspace assignments: 1-5
        # and 0 on the main (right) monitor, 6-9 on the other one
        environment.etc."sway/config.d/monitors.conf".text = ''
          output DVI-D-1 position 0 0 bg ${../../../wallpapers/painting_02.jpg} fill
          output HDMI-A-1 position 1920 0 bg ${../../../wallpapers/painting_01.jpg} fill
          focus output HDMI-A-1
          ${inputs.nixpkgs.lib.concatMapStrings (n: "workspace ${toString n} output HDMI-A-1\n") [ 1 2 3 4 5 0 ]}
          ${inputs.nixpkgs.lib.concatMapStrings (n: "workspace ${toString n} output DVI-D-1 HDMI-A-1\n") [ 6 7 8 9 ]}
        '';

        # Sway's menu bar and dock both go on the main (right) monitor
        home-manager.sharedModules = [
          {
            programs.waybar.settings.main.output = "HDMI-A-1";
            sway.dockOutput = "HDMI-A-1";
          }
        ];

        system.stateVersion = "26.11";
      }
    ];
  };
}
