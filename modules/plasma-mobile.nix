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

    environment.systemPackages = with pkgs.kdePackages; [
      angelfish        # Web browser
      plasma-dialer    # Phone calls
      plasma-phonebook # Contacts
      plasma-settings  # Settings
      qmlkonsole       # Terminal
      spacebar         # SMS
    ];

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
