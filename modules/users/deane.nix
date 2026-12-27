{ config, ... }:

{
  flake.modules.nixos.user-deane = { pkgs, ... }: {
    users.users.deane = {
      isNormalUser = true;
      description = "Ethan Dean";
      extraGroups = [ "networkmanager" "wheel" ];
      packages = with pkgs; [
        # thunderbird
      ];
    };

    home-manager.users.deane = {
      imports = [ config.flake.modules.homeManager.deane ];
    };
  };

  flake.modules.homeManager.deane = { pkgs, ... }: {
    home = {
      username = "deane";
      homeDirectory =
        if pkgs.stdenv.hostPlatform.isDarwin then "/Users/deane" else "/home/deane";
      stateVersion = "26.11";
    };

    programs.home-manager.enable = true;
  };
}
