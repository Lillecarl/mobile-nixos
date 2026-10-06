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

  config = lib.mkIf cfg.enable (
    let
      # Packages whose QML modules the mobile shell needs at runtime.
      # plasmashell is wrapped with plasma-workspace's QML paths only,
      # so anything else must be exposed via QML_IMPORT_PATH (folio dies
      # with "module X is not installed" otherwise).
      qmlPackages = with pkgs.kdePackages; [
        plasma-mobile # org.kde.plasma.private.mobileshell.*
        plasma-pa # org.kde.plasma.private.volume
        bluez-qt # org.kde.bluezqt
        plasma-nm # org.kde.plasma.networkmanagement
        powerdevil # org.kde.plasma.private.batterymonitor
      ];
    in
    {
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

      # Platform integration: without these, QKdeTheme mishandles theme
      # init and kwin segfaults in QStyleHintsPrivate::update.
      plasma-integration
      frameworkintegration
      qqc2-breeze-style
      qqc2-desktop-style
      ocean-sound-theme
    ]) ++ qmlPackages;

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
    # paths only. Point the QML engine at every package shipping shell
    # QML modules (folio dies with "module X is not installed" otherwise).
    # QML_IMPORT_PATH is honored by the QML engine at runtime.
    environment.sessionVariables.QML_IMPORT_PATH = lib.concatMapStringsSep
      ":"
      (p: "${p}/lib/qt-6/qml")
      qmlPackages;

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
  });
}
