{ config, pkgs, ... }:
{
  gtk = {
    enable = true;
    colorScheme = "dark";
    theme = {
      name = "catppuccin-mocha-lavender-standard";
      package = pkgs.catppuccin-gtk.override {
        variant = "mocha";
        accents = [ "lavender" ];
        size = "standard";
      };
    };
    # Since stateVersion 26.05 GTK 4 needs an explicit theme; HM imports its CSS.
    gtk4.theme = config.gtk.theme;
  };
}
