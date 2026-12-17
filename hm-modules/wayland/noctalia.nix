{
  config,
  lib,
  machineName,
  pkgs,
  ...
}:
let
  noctalia = "/usr/bin/noctalia";
  readSettings = path: builtins.fromTOML (builtins.readFile path);
in
{
  programs.noctalia = {
    enable = true;
    package = null;
    settings = lib.recursiveUpdate (readSettings ../../dotfiles/noctalia/config.toml) (
      readSettings ../../dotfiles/noctalia/${machineName}.toml
    );
    customPalettes.Graphite = ../../assets/noctalia/palettes/Graphite.json;
  };

  xdg.dataFile."noctalia/plugins/niri-workspace-preview".source = ../../dotfiles/noctalia/niri-workspace-preview;

  # The upstream service requires a Nix package.
  systemd.user.services.noctalia = {
    Unit = {
      Description = "Noctalia desktop shell";
      PartOf = [ config.wayland.systemd.target ];
      After = [ config.wayland.systemd.target ];
      X-Restart-Triggers = [
        "${config.xdg.configFile."noctalia/config.toml".source}"
        "${config.xdg.dataFile."noctalia/plugins/niri-workspace-preview".source}"
      ];
    };
    Service = {
      ExecStart = noctalia;
      Restart = "on-failure";
    };
    Install.WantedBy = [ config.wayland.systemd.target ];
  };

  # Retire GUI overrides only when the installed snapshot reproduces them.
  # Comparing with credentials included protects local-only settings.
  xdg.configFile."noctalia/config.toml".onChange = ''
    overrides="${config.xdg.stateHome}/noctalia/settings.toml"
    if [[ -f "$overrides" ]]; then
      # Compare two Noctalia exports so TOML formatting and key order don't matter.
      if (
        set -eo pipefail
        scratch=$(mktemp -d) || exit 1
        trap 'rm -rf -- "$scratch"' EXIT
        XDG_STATE_HOME="$scratch" ${noctalia} config export merged --credentials keep >"$scratch/base" || exit 1
        ${noctalia} config export merged --credentials keep |
          ${pkgs.gnused}/bin/sed -f ${../../dotfiles/noctalia/migrate-preview.sed} |
          ${pkgs.diffutils}/bin/cmp -s - "$scratch/base"
      ); then
        run mv --backup=numbered -- "$overrides" "$overrides.backup"
      else
        if grep -q '"teagar/niri-workspace-preview[":]' "$overrides"; then
          run ${pkgs.gnused}/bin/sed -i.preview-backup -f ${../../dotfiles/noctalia/migrate-preview.sed} "$overrides"
        fi
        echo "Noctalia retained local GUI overrides in $overrides" >&2
      fi
    fi
  '';
}
