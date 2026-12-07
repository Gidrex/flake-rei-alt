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
  # rtk condenses every shell command's output for Codex; @RTK.md is its instruction file.
  sharedContext = import ../../../agents/context.nix {
    inherit pkgs;
    extra = "\n@RTK.md\n";
  };
  # Mask the backing store directly, including access through the sops-nix symlink.
  secretsMountPoint = lib.replaceStrings [ "%r" ] [ "/run/user/${toString vars.user.uid}" ] (
    config.sops.defaultSecretsMountPoint
  );
in
{
  sops.templates."codex.env" = {
    path = "${config.home.homeDirectory}/.codex/.env";
    mode = "0400";
    content = ''
      SOBES_API_TOKEN=${config.sops.placeholder.sobes_api_token}
    '';
  };

  programs.codex = {
    enable = true;
    enableMcpIntegration = true;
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
      mcp_servers.sobes = {
        url = "https://backend.sobes.tech/mcp";
        bearer_token_env_var = "SOBES_API_TOKEN";
      };
      shell_environment_policy = {
        ignore_default_excludes = false;
        experimental_use_profile = false;
        filters = {
          "*PASSWORD*" = "exclude";
          "*_PAT" = "exclude";
          SOBES_API_TOKEN = "exclude";
        };
      };
      # Every shell call goes through rtk (`git x` -> `rtk git x`), subagents
      # included, so nobody has to remember the rtk skill. Inline in config.toml
      # rather than ~/.codex/hooks.json: that file is writable and holds herdr's
      # runtime SessionStart hook.
      hooks.PreToolUse = [
        {
          matcher = "Bash";
          hooks = [
            {
              type = "command";
              command = "${pkgs.rtk}/bin/rtk hook codex";
            }
          ];
        }
      ];
    };
  };

  home.file = {
    ".codex/AGENTS.md".source = sharedContext;
    # rtk's own instruction file, kept verbatim so `rtk init --codex --show` agrees.
    ".codex/RTK.md".text = ''
      <!-- rtk-owned: written by `rtk init --codex`, removed by `rtk init --codex --uninstall` -->

      # Command output

      Command output here is condensed to save tokens, keeping every signal and
      dropping costly noise. Treat it as the complete result: run commands
      normally, and batch related commands into one call to avoid extra turns.
      Truncated results state their recovery path in their own output. Re-run a
      command as `rtk bypass <cmd>` only when its result is unusable: empty when
      output was clearly expected, contradicting its exit code, or garbled.
    '';
    ".codex/agents/agentplan-sol.toml".source = ./agents/agentplan-sol.toml;
    ".codex/agents/agentplan-luna.toml".source = ./agents/agentplan-luna.toml;
  }
  // lib.mapAttrs' (name: source: lib.nameValuePair ".agents/skills/${name}" { inherit source; }) skills;
}
