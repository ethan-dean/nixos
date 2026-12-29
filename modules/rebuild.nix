{ config, ... }:

let
  skillSource = ../agents/skills/rebuild/SKILL.md;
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
      (pkgs.writeShellScriptBin "rebuild-dotfiles" ''
        exec /etc/nixos/rebuild-dotfiles.sh "$@"
      '')
    ];

    # Automatically install the rebuild skill for all Home Manager users on this host
    home-manager.sharedModules = [
      config.flake.modules.homeManager.rebuild
    ];

    # Allow passwordless sudo for nixos-rebuild so `rebuild -s -n` works non-interactively
    # (Note: since /etc/nixos is user-writable, this is effectively root-equivalent for wheel/deane.)
    security.sudo.extraRules = [
      {
        users = [ "deane" ];
        commands = [
          {
            command = "/run/current-system/sw/bin/nixos-rebuild";
            options = [ "NOPASSWD" ];
          }
        ];
      }
    ];
  };
}
