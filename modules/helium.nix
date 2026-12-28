{ config, inputs, ... }:

{
  flake.modules.nixos.helium = {
    imports = [
      inputs.pkg-helium.nixosModules.default
    ];

    programs.helium = {
      enable = true;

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
    # Keep "Use system title bar and borders" off: on Wayland, Helium's own frame
    # is what provides the rounded top corners. Applies while Helium is closed.
    home.activation.heliumCustomFrame = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      prefs="$HOME/.config/net.imput.helium/Default/Preferences"
      if [ -f "$prefs" ]; then
        tmp="$(mktemp)"
        ${pkgs.jq}/bin/jq '.browser.custom_chrome_frame = true' "$prefs" > "$tmp" && mv "$tmp" "$prefs"
      fi
    '';
  };
}
