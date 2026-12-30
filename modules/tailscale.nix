{ ... }:

{
  # A private network between hosts, with Tailscale's own SSH server for logging
  # in to them: no keys to copy, and nothing listening outside the network.
  # Each host joins once by hand: sudo tailscale up --ssh
  flake.modules.nixos.tailscale = {
    services.tailscale = {
      enable = true;
      # Lets hosts connect to each other directly rather than through a relay
      openFirewall = true;
      extraSetFlags = [ "--ssh" ];
    };
  };

  flake.modules.darwin.tailscale = {
    services.tailscale.enable = true;
  };
}
