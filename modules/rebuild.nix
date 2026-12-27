{ config, ... }:

let
  skillSource = ../skills/rebuild/SKILL.md;
in
{
  flake.modules.homeManager.rebuild = {
    home.file = {
      # Claude Code
      ".claude/skills/rebuild/SKILL.md".source = skillSource;
      # OpenAI Codex
      ".codex/skills/rebuild/SKILL.md".source = skillSource;
      # Shared agent skills standard (Codex / other compatible agents)
      ".agents/skills/rebuild/SKILL.md".source = skillSource;
      # Antigravity (agy) global skills
      ".gemini/config/skills/rebuild/SKILL.md".source = skillSource;
    };
  };

  flake.modules.nixos.rebuild = { pkgs, ... }: {
    environment.systemPackages = [
      (pkgs.writeShellScriptBin "rebuild" ''
        exec /etc/nixos/rebuild.sh "$@"
      '')
    ];

    # Automatically install the rebuild skill for all Home Manager users on this host
    home-manager.sharedModules = [
      config.flake.modules.homeManager.rebuild
    ];
  };
}
