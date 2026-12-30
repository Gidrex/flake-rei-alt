# Declarative xdg defaults (mimeapps.list), merged into a mutable file on activation
# (our keys win, entries added by apps stay). Foot is the folder handler (foot ships no
# MimeType of its own, so kitty-open.desktop would win inode/directory by cache order).
{
  pkgs,
  inputs,
  lib,
  config,
  ...
}:
let
  inherit (lib) mkIf;
  generated = config.xdg.configFile."mimeapps.list".source;
  textEditorEnabled = config.programs.ghostty.enable && config.programs.nixvim.enable;
  # Home Manager expands text/* from shared-mime-info. The explicit HTML rule below wins.
  textApplications = lib.genAttrs [
    "text/*"
    "application/json*"
    "application/schema+json"
    "application/sql"
    "application/toml"
    "application/typescript"
    "application/vnd.dart"
    "application/x-fishscript"
    "application/x-perl"
    "application/x-php"
    "application/x-ruby"
    "application/x-shellscript"
    "application/x-zerosize"
    "application/xml"
    "application/yaml"
    "inode/x-empty"
  ] (_: mkIf textEditorEnabled "ghostty-nvim.desktop");
  imageApplications = lib.genAttrs [
    "image/avif"
    "image/bmp"
    "image/gif"
    "image/heic"
    "image/heif"
    "image/jpeg"
    "image/jpg"
    "image/jxl"
    "image/png"
    "image/qoi"
    "image/svg+xml"
    "image/svg+xml-compressed"
    "image/tiff"
    "image/vnd.microsoft.icon"
    "image/webp"
    "image/x-icon"
    "image/x-portable-anymap"
    "image/x-portable-bitmap"
    "image/x-portable-graymap"
    "image/x-portable-pixmap"
    "image/x-tga"
    "image/x-xbitmap"
    "image/x-xpixmap"
  ] (_: "feh.desktop");
  commonApplications = textApplications // imageApplications;
  # Reuse the upstream package without bringing in its development flake inputs.
  upstream = (import (inputs.niri-autoselect + "/flake.nix")).outputs {
    self = inputs.niri-autoselect;
    inherit (inputs) nixpkgs;
  };
  cast = upstream.packages.${pkgs.stdenv.hostPlatform.system}.default;
  chooser = pkgs.xdg-desktop-portal-termfilechooser;
  portal = pkgs.xdg-desktop-portal;
  backends = {
    gnome = pkgs.xdg-desktop-portal-gnome;
    gtk = pkgs.xdg-desktop-portal-gtk;
    termfilechooser = chooser;
  };
  # On generic Linux the user bus and systemd may only search host directories.
  units = {
    xdg-desktop-portal = portal;
    xdg-document-portal = portal;
    xdg-permission-store = portal;
  }
  // lib.mapAttrs' (name: lib.nameValuePair "xdg-desktop-portal-${name}") backends;
  services = {
    "org.freedesktop.portal.Desktop" = portal;
    "org.freedesktop.portal.Documents" = portal;
    "org.freedesktop.impl.portal.PermissionStore" = portal;
  }
  // lib.mapAttrs' (name: lib.nameValuePair "org.freedesktop.impl.portal.desktop.${name}") (
    backends // { niri-autoselect = cast; }
  );
in
{
  xdg.portal = {
    enable = true;
    extraPortals = lib.attrValues backends ++ [
      cast
      pkgs.gnome-keyring
    ];
    config.niri = {
      default = [
        "gnome"
        "gtk"
      ];
      "org.freedesktop.impl.portal.Access" = "gtk";
      "org.freedesktop.impl.portal.Notification" = "gtk";
      "org.freedesktop.impl.portal.Secret" = "gnome-keyring";
      "org.freedesktop.impl.portal.ScreenCast" = "niri-autoselect";
      "org.freedesktop.impl.portal.FileChooser" = "termfilechooser";
    };
  };

  xdg.dataFile =
    lib.mapAttrs' (
      name: pkg:
      lib.nameValuePair "dbus-1/services/${name}.service" {
        source = "${pkg}/share/dbus-1/services/${name}.service";
      }
    ) services
    // {
      "applications/mimeapps.list".enable = false;
    };

  xdg.configFile =
    lib.mapAttrs' (
      name: pkg:
      lib.nameValuePair "systemd/user/${name}.service" {
        source = "${pkg}/share/systemd/user/${name}.service";
      }
    ) units
    // {
      "mimeapps.list".enable = false;
      # CachyOS gamescope can leave an empty portal directory in the user manager.
      "systemd/user/xdg-desktop-portal.service.d/unset-portal-dir.conf".text = ''
        [Service]
        UnsetEnvironment=XDG_DESKTOP_PORTAL_DIR
      '';
      "xdg-desktop-portal-termfilechooser/config".text = ''
        [filechooser]
        cmd=${chooser}/share/xdg-desktop-portal-termfilechooser/yazi-wrapper.sh
        env=TERMCMD=${lib.getExe config.programs.foot.package} --app-id=portal-yazi
        default_dir=$HOME
        open_mode=suggested
        save_mode=suggested
      '';
    };

  systemd.user.services.niri-autoselect-portal = {
    Unit = {
      Description = "Niri dynamic cast target";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
    };
    Service = {
      Type = "dbus";
      BusName = "org.freedesktop.impl.portal.desktop.niri-autoselect";
      ExecStart = lib.getExe cast;
      Restart = "on-failure";
    };
  };

  home.activation.mergeMimeapps = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    for f in ${config.xdg.configHome}/mimeapps.list ${config.xdg.dataHome}/applications/mimeapps.list; do
      # leftover link from the old symlinked setup
      if [[ -L $f && $(readlink "$f") == /nix/store/* ]]; then run rm "$f"; fi
      run mkdir -p "$(dirname "$f")"
      run ${pkgs.crudini}/bin/crudini --ini-options=nospace --merge "$f" < ${generated}
    done
  '';

  xdg = {
    mimeApps = {
      enable = true;

      defaultApplications = commonApplications // {
        "inode/directory" = mkIf config.programs.foot.enable "foot-open-folder.desktop";

        "x-scheme-handler/tg" = "org.telegram.desktop.desktop";
        "x-scheme-handler/tonsite" = "org.telegram.desktop.desktop";
        "x-scheme-handler/clash" = "clash-verge.desktop";
        "x-scheme-handler/clash-verge" = "clash-verge.desktop";
        "x-scheme-handler/discord" = "equibop.desktop";
        "x-scheme-handler/discord-1093053626198523935" = "discord-1093053626198523935.desktop";
        "x-scheme-handler/discord-990283173323739156" = "discord-990283173323739156.desktop";
        "x-scheme-handler/ror2mm" = "r2modman.desktop";
        "x-scheme-handler/claude-cli" = "claude-code-url-handler.desktop";
        "x-scheme-handler/clashmeta" = "flclash-url-handler.desktop";
        "x-scheme-handler/flclash" = "flclash-url-handler.desktop";
        "x-scheme-handler/antigravity" = "antigravity.desktop";
        "x-scheme-handler/http" = "glide-browser-bin.desktop";
        "x-scheme-handler/https" = "glide-browser-bin.desktop";
        "x-scheme-handler/chrome" = "glide-browser-bin.desktop";
        "text/html" = "glide-browser-bin.desktop";
        "application/x-extension-htm" = "glide-browser-bin.desktop";
        "application/x-extension-html" = "glide-browser-bin.desktop";
        "application/x-extension-shtml" = "glide-browser-bin.desktop";
        "application/xhtml+xml" = "glide-browser-bin.desktop";
        "application/x-extension-xhtml" = "glide-browser-bin.desktop";
        "application/x-extension-xht" = "glide-browser-bin.desktop";
        "application/pdf" = "org.kde.okular.desktop";
      };

      associations.added = commonApplications // {
        "x-scheme-handler/tg" = [
          "org.telegram.desktop.desktop"
          "userapp-AyuGram Desktop-95JMU3.desktop"
        ];
        "x-scheme-handler/tonsite" = [
          "org.telegram.desktop.desktop"
          "userapp-AyuGram Desktop-JNBMU3.desktop"
        ];
        "x-scheme-handler/clash" = "clash-verge.desktop";
        "x-scheme-handler/clash-verge" = "clash-verge.desktop";
        "x-scheme-handler/http" = "glide-browser-bin.desktop";
        "x-scheme-handler/https" = "glide-browser-bin.desktop";
        "x-scheme-handler/chrome" = "glide-browser-bin.desktop";
        "text/html" = "glide-browser-bin.desktop";
        "application/x-extension-htm" = "glide-browser-bin.desktop";
        "application/x-extension-html" = "glide-browser-bin.desktop";
        "application/x-extension-shtml" = "glide-browser-bin.desktop";
        "application/xhtml+xml" = "glide-browser-bin.desktop";
        "application/x-extension-xhtml" = "glide-browser-bin.desktop";
        "application/x-extension-xht" = "glide-browser-bin.desktop";
      };
    };

    desktopEntries.ghostty-nvim = mkIf textEditorEnabled {
      name = "Neovim (Ghostty)";
      exec = "${lib.getExe config.programs.ghostty.package} -e ${config.programs.nixvim.build.package}/bin/nvim -- %F";
      icon = "nvim";
      noDisplay = true;
    };

    desktopEntries.foot-open-folder = mkIf config.programs.foot.enable {
      name = "Foot (open folder)";
      exec = "${pkgs.foot}/bin/foot --working-directory=%f";
      mimeType = [ "inode/directory" ];
      noDisplay = true;
    };

    # Shadows /usr/share/applications/anydesk.desktop: native Wayland GTK renders the
    # remote view into a corner at fractional scale (icelake 1.5), XWayland is fine.
    desktopEntries.anydesk = {
      name = "AnyDesk";
      genericName = "AnyDesk";
      exec = "env GDK_BACKEND=x11 /usr/bin/anydesk %u";
      icon = "anydesk";
      categories = [
        "Network"
        "GTK"
      ];
      mimeType = [ "x-scheme-handler/anydesk" ];
    };
  };
}
