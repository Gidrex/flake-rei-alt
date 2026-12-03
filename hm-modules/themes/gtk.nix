{ config, pkgs, ... }:
{
  gtk = {
    enable = true;
    colorScheme = "dark";
    font = {
      name = "GeistMono Nerd Font Mono";
      size = 11;
      package = pkgs.nerd-fonts.geist-mono;
    };
    iconTheme = {
      name = "Colloid-Teal-Catppuccin-Dark";
      package = pkgs.colloid-icon-theme.override {
        schemeVariants = [ "catppuccin" ];
        colorVariants = [ "teal" ];
      };
    };
    theme = {
      name = "Orchis-Dark";
      package = pkgs.orchis-theme.overrideAttrs (old: {
        nativeBuildInputs = old.nativeBuildInputs ++ [ pkgs.python3 ];
        postInstall = (old.postInstall or "") + ''
          python3 ${./orchis-palette.py} $out/share/themes/Orchis-Dark
          for css in $out/share/themes/Orchis-Dark/gtk-4.0/gtk.css $out/share/themes/Orchis-Dark/gtk-4.0/gtk-dark.css; do
            if [ -f "$css" ]; then
              substituteInPlace "$css" --replace-fail '#2C2C2C' '#1e1e2e' --replace-fail '#3281EA' '#b4befe' --replace-fail '#dfdfdf' '#cdd6f4'
            fi
          done
        '';
      });
    };
    # Since stateVersion 26.05 GTK 4 needs an explicit theme; HM imports its CSS.
    gtk4.theme = config.gtk.theme;
  };
}
