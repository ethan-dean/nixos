{ ... }:

{
  flake.modules.nixos.input = {
    services.xserver.xkb = {
      layout = "us";
      variant = "";
      # swap_alt_win puts Super next to the space bar, where Cmd is on a Mac
      options = "ctrl:nocaps,altwin:swap_alt_win";
    };
    console.useXkbConfig = true;

    services.libinput = {
      enable = true;
      touchpad.naturalScrolling = true;
      mouse.naturalScrolling = true;
    };

    programs.dconf.profiles.user.databases = [
      {
        lockAll = true;
        settings = {
          "org/gnome/desktop/input-sources" = {
            xkb-options = [ "ctrl:nocaps" "altwin:swap_alt_win" ];
          };
          "org/gnome/desktop/peripherals/touchpad" = {
            natural-scroll = true;
          };
          "org/gnome/desktop/peripherals/mouse" = {
            natural-scroll = true;
          };
        };
      }
    ];
  };
}
