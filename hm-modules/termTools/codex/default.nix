# The Codex binary is system-managed. Home Manager merges settings into its writable config.
{
  config,
  lib,
  pkgs,
  vars,
  ...
}:
let
  skills = import ../../../agents/skills.nix { inherit pkgs; } // {
    agentplan = ./skills/agentplan;
  };
  sharedContext = import ../../../agents/context.nix { inherit pkgs; };
  # Mask the backing store directly, including access through the sops-nix symlink.
  secretsMountPoint = lib.replaceStrings [ "%r" ] [ "/run/user/${toString vars.user.uid}" ] (
    config.sops.defaultSecretsMountPoint
  );
in
{
  programs.codex = {
    enable = true;
    package = null;
    mutableSettings = true;
    settings = {
      approval_policy = "never";
      default_permissions = "local-without-secrets";
      permissions.local-without-secrets = {
        network.enabled = true;
        filesystem = {
          ":root" = "read";
          "${config.home.homeDirectory}" = "write";
          ":tmpdir" = "write";
          ":slash_tmp" = "write";
          "/var/tmp" = "write";
          "${secretsMountPoint}" = "deny";
          "${config.sops.age.keyFile}" = "deny";
          "~/.ssh" = "deny";
          "~/.gnupg" = "deny";
          "~/.netrc" = "deny";
          "~/.git-credentials" = "deny";
          "~/.codex/auth.json" = "deny";
          "${config.xdg.configHome}/gh/hosts.yml" = "deny";
          glob_scan_max_depth = 4;
          ":workspace_roots" = {
            "." = "write";
            "**/.env" = "deny";
            "**/.env.*" = "deny";
          };
        };
      };
      shell_environment_policy = {
        ignore_default_excludes = false;
        experimental_use_profile = false;
        filters = {
          "*PASSWORD*" = "exclude";
          "*_PAT" = "exclude";
        };
      };
    };
  };

  home.file = {
    ".codex/AGENTS.md".source = sharedContext;
    ".codex/agents/agentplan-sol.toml".source = ./agents/agentplan-sol.toml;
    ".codex/agents/agentplan-luna.toml".source = ./agents/agentplan-luna.toml;
  }
  // lib.mapAttrs' (name: source: lib.nameValuePair ".agents/skills/${name}" { inherit source; }) skills;
}
