#
# This file represents safe opinionated defaults for a Plasma Mobile 6 system.
#
# NOTE: this file and any it imports **have** to be safe to import from
#       an end-user's config.
#
# Upstream nixpkgs packages the Plasma Mobile shell and phone apps as Qt6/KDE
# packages, but provides no NixOS module wiring them into a session. This
# module provides that wiring, modeled on the Phosh module.
#
{ config, lib, pkgs, ... }:

let
  cfg = config.mobile.plasma-mobile;
in
{
  options.mobile.plasma-mobile = with lib; {
    enable = mkEnableOption "Plasma Mobile 6 phone environment";

    user = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = ''
        Username of the session user the Plasma Mobile session
        automatically logs in as.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    mobile.beautification = {
      silentBoot = lib.mkDefault true;
      splash = lib.mkDefault true;
    };

    services.displayManager = {
      sessionPackages = [ pkgs.kdePackages.plasma-mobile ];
      defaultSession = lib.mkDefault "plasma-mobile";
      autoLogin = {
        enable = true;
        user = cfg.user;
      };
    };

    services.displayManager.sddm = {
      enable = true;
      wayland.enable = true;
    };

    environment.systemPackages = with pkgs; [
      xkeyboard_config # Keyboard layouts (greeter "???" without it)
    ] ++ (with pkgs.kdePackages; [
      # The mobile shell itself. sessionPackages alone does not put its
      # data dirs on the system path (no wayland-sessions/ in sw/share),
      # so without this plasmashell finds no "org.kde.plasma.mobileshell".
      plasma-mobile

      angelfish        # Web browser
      plasma-dialer    # Phone calls
      plasma-phonebook # Contacts
      plasma-settings  # Settings
      qmlkonsole       # Terminal
      spacebar         # SMS
      plasma-keyboard  # Virtual keyboard

      # Session runtime: startplasmamobile execs these by bare name,
      # so they must be on PATH (this is what exit 127 was).
      plasma-workspace
      kwin
      kscreen
      powerdevil
      polkit-kde-agent-1
      breeze
      breeze-icons
      xdg-desktop-portal-kde

      # Session plumbing stock plasma6 always has: Xwayland (kwin spawns
      # it; without the binary the session stalls), xkbcomp (keymaps),
      # kded (helper service others block on), kglobalacceld (shortcuts),
      # kde-cli-tools (kbuildsycoca), kactivitymanagerd, qtwayland, qtsvg.
      xwayland
      xorg.xkbcomp
      kded
      kglobalacceld
      kde-cli-tools
      kactivitymanagerd
      qtwayland
      qtsvg

      # Volume UI + QML backend. The mobile shell's AudioInfo imports
      # org.kde.plasma.private.volume, which lives here; without it the
      # folio homescreen fails to load.
      plasma-pa

      # Platform integration: without these, QKdeTheme mishandles theme
      # init and kwin segfaults in QStyleHintsPrivate::update.
      plasma-integration
      frameworkintegration
      qqc2-breeze-style
      qqc2-desktop-style
      ocean-sound-theme
    ]);

    # environment.pathsToLink is a finite allowlist without any Plasma
    # entries. Stock plasma6 links all of /share (+/libexec for drkonqi);
    # do the same so shells, sessions, sycoca data and helpers resolve.
    environment.pathsToLink = [
      "/share"
      "/libexec"
    ];

    # Virtual keyboard: kwin knows plasma-keyboard via
    # X-KDE-Wayland-VirtualKeyboard, but nothing starts the daemon, so no
    # keyboard ever appears. Start it with the session.
    systemd.user.services.plasma-keyboard = {
      description = "Plasma Mobile virtual keyboard";
      wantedBy = [ "graphical-session.target" ];
      serviceConfig = {
        ExecStart = "${pkgs.kdePackages.plasma-keyboard}/bin/plasma-keyboard";
        Restart = "on-failure";
      };
    };
    # Qt reads keyboard layouts from here (greeter "???" without it).
    environment.variables.QT_XKB_CONFIG_ROOT =
      "${pkgs.xkeyboard_config}/share/X11/xkb";

    # plasmashell is wrapped at build time with plasma-workspace's QML
    # paths only, so the mobile shell's private modules
    # (org.kde.plasma.private.mobileshell.*) are invisible to it.
    # QML_IMPORT_PATH is honored by the QML engine at runtime.
    environment.sessionVariables.QML_IMPORT_PATH =
      "${pkgs.kdePackages.plasma-mobile}/lib/qt-6/qml";

    # NOTE: no /lib/firmware symlink here. The kernel loader's search path
    # already points at the merged firmware store dir
    # (/sys/module/firmware_class/parameters/path), which serves everything
    # including the Adreno blobs -- a /lib symlink would only duplicate it.

    # Software rendering fallback. The GPU initializes (renderD128 live,
    # kwin submits work) but the zap shader never loads, and kwin
    # submissions have hung the GPU at least once (hangcheck recover).
    # Until the GPU is trustworthy, prefer llvmpipe where the stack
    # honors this. NOTE: kwin still opens renderD128 regardless.
    environment.variables.LIBGL_ALWAYS_SOFTWARE = "true";

    hardware.sensor.iio.enable = true;

    hardware.bluetooth.enable = true;
    networking.networkmanager.enable = true;
    networking.wireless.enable = lib.mkDefault false;
    networking.modemmanager.enable = true;
    services.pipewire.enable = lib.mkDefault true;
    services.pulseaudio.enable = lib.mkDefault false;
    powerManagement.enable = true;
    services.libinput.enable = true;

    assertions = [
      { assertion = cfg.user != null;
        message = ''
          `mobile.plasma-mobile.user` not set.
            When enabling Plasma Mobile, you need to set
            `mobile.plasma-mobile.user` to the username of the session user.
        '';
      }
    ];
  };
}
