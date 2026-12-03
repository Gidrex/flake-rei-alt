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
        postPatch = (old.postPatch or "") + ''
          # The installer uses which, which is absent in the Nix build sandbox.
          substituteInPlace core.sh --replace-fail 'which sassc' 'command -v sassc'
        '';
        postInstall = (old.postInstall or "") + ''
          python3 ${./orchis-palette.py} "$out/share/themes/Orchis-Dark"
        '';
      });
    };
    # Since stateVersion 26.05 GTK 4 needs an explicit theme; HM imports its CSS.
    gtk4.theme = config.gtk.theme;
  };
}
