# Pi coding agent: shared context, skills and MCP live in agents/.
# Auth: apiKey uses `!command` so sops files are read at request time;
# nothing secret lands in the store (only the file path, like opencode's {file:}).
{
  config,
  lib,
  machineName,
  pkgs,
  ...
}:
let
  sharedSkills = import ../../../agents/skills.nix { inherit pkgs; };
  sharedContext = import ../../../agents/context.nix { inherit pkgs; };
  # REA and Ghidra are installed locally on tigerlake, for Pi only.
  hasRea = machineName == "tigerlake";
  reaHome = "${config.home.homeDirectory}/.local/share/rea";
  piMcp = import ../../../agents/mcp-json.nix {
    inherit config lib pkgs;
    extraServers = lib.optionalAttrs hasRea {
      rea = {
        command = "${reaHome}/node_modules/.bin/rea";
        args = [ "mcp" ];
        env = {
          GHIDRA_INSTALL_DIR = "${reaHome}/ghidra_12.1.4_PUBLIC";
          JAVA_HOME = pkgs.jdk21_headless.home;
        };
      };
    };
  };
in
{
  programs.pi-coding-agent = {
    enable = true;

    # npx for MCP servers + npm for pi packages (uv/rtk already global).
    extraPackages = [ pkgs.nodejs ];

    context = "${sharedContext}";

    settings = {
      defaultProvider = "opencode-go";
      defaultModel = "muse-spark-1.3-contributor";
      defaultThinkingLevel = "xhigh";
      skills = map toString (lib.attrValues sharedSkills);
    };

    models = {
      "$schema" = "https://pi.dev/schemas/models.schema.json";
      providers = {
        agentrouter = {
          name = "AgentRouter";
          baseUrl = "https://agentrouter.org/v1";
          api = "openai-responses";
          apiKey = "!cat ${lib.escapeShellArg config.sops.secrets.agentrouter_api_key.path}";
          headers."User-Agent" = "claude-cli/2.0.30 (external, cli)";
          models =
            let
              model = id: name: {
                inherit id name;
                reasoning = true;
                input = [
                  "text"
                  "image"
                ];
                cost = {
                  input = 0;
                  output = 0;
                  cacheRead = 0;
                  cacheWrite = 0;
                };
                contextWindow = 1050000;
                maxTokens = 128000;
              };
            in
            [
              (model "gpt-6.2-sol" "GPT-6.2 Sol")
              (model "gpt-6.2-astra" "GPT-6.2 Astra")
            ];
        };
        # No `models` list here: a bare `{ id = ...; }` replaces the catalog entry
        # and resets contextWindow to pi's 128k default (modelFromJson).
        # The catalog already knows muse-spark-1.3 (1048576 ctx / 131072 max).
        opencode-go = {
          baseUrl = "https://opencode.ai/inference/go/v1";
          api = "openai-responses";
          apiKey = "!cat ${config.sops.secrets.opencode_api_key.path}";
        };
        openrouter = {
          baseUrl = "https://openrouter.ai/api/v1";
          api = "openai-completions";
          apiKey = "!cat ${config.sops.secrets.openrouter_api_key.path}";
          models = [ ];
        };
      };
    };
  };

  home.file.".pi/agent/mcp.json".source = piMcp;
  home.file.".pi/agent/skills/reverse-engineer-anything" = lib.mkIf hasRea {
    source = config.lib.file.mkOutOfStoreSymlink "${reaHome}/node_modules/rea-agents/skills/reverse-engineer-anything";
  };
}
