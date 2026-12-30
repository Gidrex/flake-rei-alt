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
}
