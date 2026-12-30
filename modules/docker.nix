{ ... }:

{
  # Rootless: the daemon runs as the user, so no sudo and no "docker" group,
  # which would amount to passwordless root. NixOS only: macOS needs a VM
  flake.modules.nixos.docker = {
    virtualisation.docker.rootless = {
      enable = true;
      # Points the docker command at the user's daemon
      setSocketVariable = true;
    };
  };
}
