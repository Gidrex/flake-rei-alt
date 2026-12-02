{ pkgs, ... }:
{
  qt = {
    enable = true;
    platformTheme.name = "qtct";
    style.name = "kvantum";
    # Home Manager selects the Kvantum plugins for both Qt 5 and Qt 6.
    qt5ctSettings.Appearance.style = "kvantum";
    qt6ctSettings.Appearance.style = "kvantum";
    kvantum = {
      enable = true;
      settings.General.theme = "catppuccin-mocha-lavender";
      themes = [
        (pkgs.catppuccin-kvantum.override {
          variant = "mocha";
          accent = "lavender";
        })
      ];
    };
  };
}
