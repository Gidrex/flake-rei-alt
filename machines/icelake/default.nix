{ machineName, ... }:
{
  programs.foot.settings.main.font = "GeistMonoNerdFontMono:size=10";
  programs.ghostty = {
    enable = true;
    settings.font-size = 12;
  };

  home.sessionVariables.FLAKE_MACHINE = machineName;
}
