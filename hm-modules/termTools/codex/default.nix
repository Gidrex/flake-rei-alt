# The Codex binary is system-managed. Home Manager merges settings into its writable config.
{
  config,
  lib,
  pkgs,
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
      default_permissions = ":danger-full-access";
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
    };
  };

  # Keep all user hooks in the writable JSON file that herdr updates at runtime.
  home.activation.codexHooks = lib.hm.dag.entryAfter [ "writeBoundary" ] (
    lib.hm.generators.mkImpureConfigMerger {
      inherit pkgs;
      format = "json";
      empty = "{}";
      path = "${config.home.homeDirectory}/.codex/hooks.json";
      jqOperation = "$dynamic * $static";
      staticSettings = (pkgs.formats.json { }).generate "codex-hooks.json" {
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
    }
  );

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
