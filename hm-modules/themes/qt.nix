{
  config,
  lib,
  pkgs,
  ...
}:
let
  qtctSettings = {
    Appearance = {
      style = "kvantum";
      icon_theme = config.gtk.iconTheme.name;
      # Use the desktop's file chooser instead of Qt's compact fallback dialog.
      standard_dialogs = "xdgdesktopportal";
    };
    Fonts = {
      general = ''"${config.gtk.font.name},${toString config.gtk.font.size}"'';
      fixed = ''"${config.gtk.font.name},${toString config.gtk.font.size}"'';
    };
  };
in
{
  xdg.desktopEntries."com.ayugram.desktop" = {
    name = "AyuGram Desktop";
    icon = "com.ayugram.desktop";
    exec = "env -u GTK_THEME QT_QPA_PLATFORMTHEME=qt5ct QT_STYLE_OVERRIDE=kvantum QT_PLUGIN_PATH=${config.systemd.user.sessionVariables.QT_PLUGIN_PATH} /usr/bin/AyuGram -- %U";
    terminal = false;
    categories = [
      "Network"
      "InstantMessaging"
      "Qt"
    ];
    mimeType = [
      "x-scheme-handler/tg"
      "x-scheme-handler/tonsite"
    ];
    # D-Bus activation would bypass the environment specified in Exec.
    settings.DBusActivatable = "false";
  };

  # Inherit the theme and Qt platform settings even when a distro desktop file
  # or D-Bus activation starts AyuGram instead of the Home Manager launcher.
  home.sessionVariables = {
    GTK_THEME = lib.mkForce "Orchis-Dark";
    QT_QPA_PLATFORMTHEME = lib.mkForce "qt5ct";
    QT_STYLE_OVERRIDE = lib.mkForce "kvantum";
  };

  # Native distro apps must use plugins built against their own Qt first.
  # Qtct remains available from the Nix profile when the host does not ship it.
  home.sessionSearchVariables.QT_PLUGIN_PATH = lib.mkIf config.targets.genericLinux.enable (
    lib.mkBefore [
      "/usr/lib/qt6/plugins"
      "/usr/lib/qt/plugins"
    ]
  );
  # HM's Qt module otherwise writes its own plugin-only list for systemd apps.
  systemd.user.sessionVariables.QT_PLUGIN_PATH = lib.mkForce (
    lib.concatStringsSep ":" config.home.sessionSearchVariables.QT_PLUGIN_PATH
  );

  qt = {
    enable = true;
    platformTheme.name = "qtct";
    style.name = "kvantum";
    # Home Manager selects the Kvantum plugins for both Qt 5 and Qt 6.
    qt5ctSettings = qtctSettings;
    qt6ctSettings = qtctSettings;
    kvantum = {
      enable = true;
      settings.General.theme = "OrchisDark";
      themes = [
        (pkgs.stdenvNoCC.mkDerivation {
          pname = "orchis-kvantum";
          version = "unstable-b2a9691";
          src = pkgs.fetchFromGitHub {
            owner = "vinceliuice";
            repo = "Orchis-kde";
            rev = "b2a96919eee40264e79db402b915f926436100ad";
            hash = "sha256-mO1AVrnXNdg3Rftj0cQWef/RrBgSDy5kaMHagwKywEo=";
          };
          nativeBuildInputs = [ pkgs.python3 ];
          dontBuild = true;
          installPhase = ''
            runHook preInstall
            mkdir -p $out/share/Kvantum
            cp -r Kvantum/Orchis $out/share/Kvantum/
            python3 ${./orchis-palette.py} $out/share/Kvantum/Orchis/OrchisDark.svg $out/share/Kvantum/Orchis/OrchisDark.kvconfig
            runHook postInstall
          '';
        })
      ];
    };
  };
}
