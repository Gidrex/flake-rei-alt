{ machineName, ... }:
{
  programs.foot.settings.main.font = "GeistMonoNerdFontMono:size=16";
  programs.ghostty = {
    enable = true;
    settings.font-size = 17;
  };

  home.sessionVariables.FLAKE_MACHINE = machineName;

  systemd.user.services.niri-lid-inhibit = {
    Unit = {
      Description = "Keep the closed laptop awake when external displays disconnect";
      PartOf = [ "niri.service" ];
    };
    Service = {
      ExecStart = ''systemd-inhibit --what=handle-lid-switch --who=Niri "--why=Keep running without external displays" sleep infinity'';
      Restart = "on-failure";
    };
    Install.WantedBy = [ "niri.service" ];
  };

  systemd.user.services.factorio = {
    Unit.Description = "Factorio headless server";
    Service = {
      WorkingDirectory = "%S/factorio";
      ExecStart = "%h/.local/share/Steam/steamapps/common/Factorio/bin/x64/factorio --config config.ini --mod-directory mods --server-settings server-settings.json --start-server-load-latest --port 34197";
      KillSignal = "SIGINT";
      TimeoutStopSec = "120s";
      UMask = "0077";
    };
  };
}
