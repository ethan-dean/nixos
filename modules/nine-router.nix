{ config, ... }:
{
  flake.modules.nixos.nine-router = {
    virtualisation.docker.enable = true;
    virtualisation.oci-containers = {
      backend = "docker";
      containers.nine-router = {
        image = "ghcr.io/decolua/9router:latest";
        ports = [ "127.0.0.1:20128:20128" ];
        volumes = [ "/home/deane/.9router:/app/data" ];
        environment = {
          DATA_DIR = "/app/data";
          HOSTNAME = "0.0.0.0";
          NEXT_PUBLIC_BASE_URL = "http://localhost:20128";
          PORT = "20128";
          INITIAL_PASSWORD="secure-password";
        };
      };
    };
    systemd.tmpfiles.rules = [
      "d /home/deane/.9router 0700 deane users -"
    ];
    home-manager.sharedModules = [
      config.flake.modules.homeManager.nine-router
    ];
  };
  flake.modules.homeManager.nine-router = {
    home.file.".claude/settings.json".text = builtins.toJSON {
      env = {
        ANTHROPIC_BASE_URL = "http://127.0.0.1:20128/v1";
        ANTHROPIC_MODEL = "claude-free-combo";
      };
    };
  };
}
