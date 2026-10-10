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
        bluedevil # org.kde.bluedevil.*, org.kde.plasma.private.bluetooth
        kirigami-addons # org.kde.kirigamiaddons.* (plasma-camera needs it)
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

    # kscreenlocker authenticates against the "kde" PAM service. Stock
    # plasma6 defines it; without it PAM falls through to pam_warn and
    # every unlock attempt fails no matter the password. (Same shape as
    # nixpkgs plasma6.nix; no fprintd/p11 here.)
    security.pam.services.kde = {
      allowNullPassword = true;
      kwallet = {
        enable = true;
        package = pkgs.kdePackages.kwallet-pam;
      };
      fprintAuth = false;
      p11Auth = false;
    };

    environment.systemPackages = with pkgs; [
      xkeyboard_config # Keyboard layouts (greeter "???" without it)
      mesa-demos # eglinfo/glxinfo: verify freedreno vs llvmpipe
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
      bluedevil # Bluetooth KCM, applet backend, kded module
      polkit-kde-agent-1
      breeze
      breeze-icons
      xdg-desktop-portal-kde

      # Session plumbing stock plasma6 always has: Xwayland (kwin spawns
      # it; without the binary the session stalls), xkbcomp (keymaps),
      # kded (helper service others block on), kglobalacceld (shortcuts),
      # kde-cli-tools (kbuildsycoca), kactivitymanagerd, qtwayland, qtsvg.
      xwayland
      xkbcomp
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

    # alsa-lib's compiled-in ucm2 dir points at its own store path, so
    # board profiles merged into the system path (e.g. Fairphone/fp4
    # from the device port) are invisible: `alsaucm listcards` is
    # empty and PipeWire falls back to Dummy Output. Point it at the
    # merged tree. (/run/current-system is stable across switches.)
    environment.sessionVariables.ALSA_CONFIG_UCM2 =
      "/run/current-system/sw/share/alsa/ucm2";

    # NOTE: no /lib/firmware symlink here. The kernel loader's search path
    # already points at the merged firmware store dir
    # (/sys/module/firmware_class/parameters/path), which serves everything
    # including the Adreno blobs -- a /lib symlink would only duplicate it.

    # GPU rendering. Verified on-device: the kernel side initializes
    # (gpu-initialized:1, revision 619, fences retire) and the zap
    # shader loads silently from the firmware path -- the earlier
    # "never loads" reading was wrong. Mesa ships msm_dri.so, so let
    # kwin use freedreno. If the GPU ever hangs, set
    # LIBGL_ALWAYS_SOFTWARE=true here to fall back to llvmpipe.

    hardware.sensor.iio.enable = true;

    hardware.bluetooth.enable = true;
    networking.networkmanager.enable = true;
    networking.wireless.enable = lib.mkDefault false;
    networking.modemmanager.enable = true;
    services.pipewire.enable = lib.mkDefault true;
    services.pulseaudio.enable = lib.mkDefault false;
    powerManagement.enable = true;
    # Battery status: PowerDevil reads capacity over D-Bus from UPower,
    # which enumerates /sys/class/power_supply (qcom_qg + pm7250b-charger
    # on qcom phones). Without this the kernel exposes everything and
    # Plasma still shows no battery.
    services.upower.enable = true;
    services.libinput.enable = true;

    # Haptics and LED feedback: the shell and the lockscreen ask
    # feedbackd over D-Bus and log "vibration failed" without it. Its
    # udev rules already know vibra drivers such as aw8695-haptics.
    programs.feedbackd.enable = true;
    # feedbackd keeps its profile in GSettings, which needs dconf.
    programs.dconf.enable = true;

    # Call audio routing for plasma-dialer, which links libcallaudio and
    # asks the daemon over the session bus; it is D-Bus activated.
    services.dbus.packages = [ pkgs.callaudiod ];
    users.users = lib.mkIf (cfg.user != null) {
      ${cfg.user}.extraGroups = [ "feedbackd" ];
    };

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
