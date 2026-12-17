{ config, ... }:
let
  # Moved to sops/api.yaml; defaultSopsFile stays secrets.yaml
  apiSecrets = [
    "agentrouter_api_key"
    "opencode_api_key"
    "openrouter_api_key"
    "deepseek_api_key"
    "sobes_api_token"
    "vercel_gateway_api_key"
    "telegram_api_id"
    "telegram_api_hash"
    "telegram_session_string"
  ];
in
{
  sops = {
    defaultSopsFile = ../../sops/secrets.yaml;
    defaultSopsFormat = "yaml";
    age.keyFile = "${config.xdg.configHome}/sops/age/keys.txt";

    secrets = {
      gdrive_client_id = { };
      gdrive_secret = { };
      gdrive_token = { };
      private_ssh = { };
      private_ssh_github = { };
      gitlab_pat = { };
    }
    // builtins.listToAttrs (
      map (name: {
        inherit name;
        value = {
          sopsFile = ../../sops/api.yaml;
        };
      }) apiSecrets
    );
  };
}
