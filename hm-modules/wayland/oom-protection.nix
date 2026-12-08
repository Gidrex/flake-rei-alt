{
  config,
  lib,
  pkgs,
  ...
}:
let
  run =
    score:
    "systemd-run --user --quiet --collect --expand-environment=no --property=Type=exec --property=OOMPolicy=continue --property=ManagedOOMPreference=omit --property=OOMScoreAdjust=${toString score}";
  glideScore = -750;
  # Gecko sets the main process score to zero once during startup.
  restoreGlideScore = pkgs.writeShellScript "restore-glide-oom-score" ''
    set -euo pipefail
    [[ -n ''${MAINPID:-} ]] || exit 0
    for ((attempt = 0; attempt < 600; attempt++)); do
      [[ -r /proc/$MAINPID/oom_score_adj ]] || exit 0
      IFS= read -r score < "/proc/$MAINPID/oom_score_adj" || exit 0
      if [[ $score == 0 ]]; then
        exec /usr/bin/choom -n ${toString glideScore} -p "$MAINPID"
      fi
      ${pkgs.coreutils}/bin/sleep 0.1
    done
  '';
  glide = "${run glideScore} --no-block --property=ExecStartPost=-${restoreGlideScore} -- /usr/bin/glide-bin";
  telegram = "${run (-900)} -- /usr/bin/Telegram";
  desktopEntries = {
    glide-browser-bin = {
      desktopName = "Glide Browser";
      icon = "glide-bin";
      exec = "${glide} %u";
      categories = [
        "Network"
        "WebBrowser"
      ];
      mimeTypes = [
        "application/json"
        "application/pdf"
        "application/rdf+xml"
        "application/rss+xml"
        "application/x-xpinstall"
        "application/xhtml+xml"
        "application/xml"
        "audio/flac"
        "audio/ogg"
        "audio/webm"
        "image/avif"
        "image/gif"
        "image/jpeg"
        "image/png"
        "image/svg+xml"
        "image/webp"
        "text/html"
        "text/xml"
        "video/ogg"
        "video/webm"
        "x-scheme-handler/chrome"
        "x-scheme-handler/http"
        "x-scheme-handler/https"
        "x-scheme-handler/mailto"
      ];
      actions = {
        new-window = {
          name = "New Window";
          exec = "${glide} --new-window %u";
        };
        new-private-window = {
          name = "New Private Window";
          exec = "${glide} --private-window %u";
        };
        open-profile-manager = {
          name = "Open Profile Manager";
          exec = "${glide} --ProfileManager";
        };
      };
    };

    "org.telegram.desktop" = {
      desktopName = "Telegram";
      icon = "org.telegram.desktop";
      exec = "${telegram} -- %U";
      categories = [
        "Chat"
        "Network"
        "InstantMessaging"
        "Qt"
      ];
      mimeTypes = [
        "x-scheme-handler/tg"
        "x-scheme-handler/tonsite"
        "x-scheme-handler/ton"
      ];
      actions.quit = {
        name = "Quit Telegram";
        icon = "application-exit";
        exec = "${telegram} -quit";
      };
    };

    "com.ayugram.desktop" = {
      desktopName = "AyuGram Desktop";
      icon = "com.ayugram.desktop";
      exec = "${run (-900)} -- /usr/bin/env -u GTK_THEME QT_QPA_PLATFORMTHEME=qt5ct QT_STYLE_OVERRIDE=kvantum QT_PLUGIN_PATH=${config.systemd.user.sessionVariables.QT_PLUGIN_PATH} /usr/bin/AyuGram -- %U";
      categories = [
        "Network"
        "InstantMessaging"
        "Qt"
      ];
      mimeTypes = [
        "x-scheme-handler/tg"
        "x-scheme-handler/tonsite"
      ];
    };

    clash-verge = {
      desktopName = "Clash Verge";
      icon = "clash-verge";
      exec = "${run (-900)} -- /usr/bin/clash-verge %u";
      categories = [ "Network" ];
      mimeTypes = [
        "x-scheme-handler/clash"
        "x-scheme-handler/clash-verge"
      ];
    };
  };
in
{
  xdg.configFile."systemd/user.conf.d/60-oom-protection.conf".source = ../../dotfiles/systemd/user-oom-defaults.conf;

  xdg.configFile."noctalia/60-systemd-launch.toml".source = ../../dotfiles/systemd/noctalia-systemd-launch.toml;

  systemd.user.services.noctalia = {
    Unit = {
      Description = "Noctalia desktop shell";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "/usr/bin/noctalia";
      Restart = "on-failure";
      RestartSec = "2s";
      OOMPolicy = "continue";
      OOMScoreAdjust = -1000;
      ManagedOOMPreference = "omit";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  # Prefer these entries to the distro launchers in XDG_DATA_DIRS.
  xdg.dataFile = lib.mapAttrs' (
    name: entry:
    let
      item = pkgs.makeDesktopItem (entry // { inherit name; });
      path = "applications/${name}.desktop";
    in
    lib.nameValuePair path { source = "${item}/share/${path}"; }
  ) desktopEntries;
}
