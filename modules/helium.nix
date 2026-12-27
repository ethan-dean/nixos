{ config, inputs, ... }:

{
  flake.modules.nixos.helium = {
    imports = [
      inputs.pkg-helium.nixosModules.default
    ];

    programs.helium = {
      enable = true;

      # Command-line flags passed to Helium on every launch
      flags = [
        # Avoid Wayland subsurface/shader glitches with rounded-window-corners-reborn
        "--ozone-platform=x11"
      ];

      # Chromium enterprise policies written to /etc/chromium/policies/managed/
      policies = {
        # Enable Memory Saver (High Efficiency Mode)
        "HighEfficiencyModeEnabled" = true;
        # Aggressiveness: 0 = Moderate, 1 = Balanced, 2 = Maximum
        "MemorySaverModeSavings" = 2;

        # Disable page preloading / network prediction (2 = Never predict)
        "NetworkPredictionOptions" = 2;

        # Stop background apps from running after Helium closes
        "BackgroundModeEnabled" = false;

        # Optional: Disable GPU hardware acceleration if needed
        # "HardwareAccelerationModeEnabled" = false;
      };
    };

    home-manager.sharedModules = [
      config.flake.modules.homeManager.helium
    ];
  };

  flake.modules.homeManager.helium = { lib, pkgs, ... }: {
    # Declaratively enable "Use system title bar and borders" so Helium drops
    # its client-side shadow margin (_GTK_FRAME_EXTENTS) and gets clean rounded
    # corners from the compositor.
    home.activation.heliumSystemTitleBar = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      prefs="$HOME/.config/net.imput.helium/Default/Preferences"
      if [ -f "$prefs" ]; then
        tmp="$(mktemp)"
        ${pkgs.jq}/bin/jq '.browser.custom_chrome_frame = false' "$prefs" > "$tmp" && mv "$tmp" "$prefs"
      fi
    '';
  };
}
