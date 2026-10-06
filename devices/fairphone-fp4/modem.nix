{ config, lib, pkgs, ... }:

# Modem + WLAN bringup for the Fairphone 4 (mirrors Nura's
# soc-qcom-modem stack: msm-modem + tqftpserv + q6voiced).
#
# The MPSS remoteproc does not auto-boot on this device, so a oneshot
# starts it. rmtfs serves the modem EFS (needs /dev/qcom_rmtfs_mem1),
# qrtr-ns is the QMI name service everything resolves through, and
# tqftpserv proxies modem files. The wlan protection domain (and with
# it ath10k/wlan0) only comes up once this stack runs.
#
# tqftpserv is overridden to a 2025 snapshot: the pinned nixpkgs has a
# 2020 build whose path translation only knows
# /readonly/firmware/image/, so the modem's
# /readonly/vendor/firmware/wlanmdsp.mbn requests are rejected and the
# wlan PD never boots. The new one also handles .zst and resolves via
# the firmware_class sysfs path.
let
  # Pinned nixpkgs carries 2020-era qrtr/tqftpserv. The 2020 qrtr has no
  # pkgconfig file (meson cannot find it) and the 2020 tqftpserv path
  # translation only knows /readonly/firmware/image/, so the modem's
  # /readonly/vendor/firmware/wlanmdsp.mbn requests are rejected and the
  # wlan PD never boots. Revisions/hashes mirror current nixpkgs.
  qrtr-new = pkgs.qrtr.overrideAttrs (old: {
    version = "1.2";
    src = pkgs.fetchFromGitHub {
      owner = "linux-msm";
      repo = "qrtr";
      tag = "v1.2";
      hash = "sha256-plVPR3BKtMLSVgTK8TPFbt5vuo9ZovEGz6qJzUZ33G4=";
    };
    # Upstream moved to meson; the pinned derivation predates it.
    nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ (with pkgs; [
      meson
      ninja
      pkg-config
    ]);
    buildInputs = (old.buildInputs or [ ]) ++ (with pkgs; [
      systemd
    ]);
  });
  rmtfs-new = pkgs.rmtfs.override {
    qrtr = qrtr-new;
  };
  tqftpserv-new = (pkgs.tqftpserv.override {
    qrtr = qrtr-new;
  }).overrideAttrs (old: {
    version = "1.1-unstable-2025-08-01";
    src = pkgs.fetchFromGitHub {
      owner = "linux-msm";
      repo = "tqftpserv";
      rev = "408ca1ed5e4e0a9ac3650b13d3f3c60079b3e2a3";
      hash = "sha256-IlM/HVdo/7cA9NnJrCW/B0yKks5jWYqxRyy3ay4wDr8=";
    };
    buildInputs = (old.buildInputs or [ ]) ++ [ pkgs.zstd ];
    # Patches from the pinned 2020 derivation do not apply upstream.
    patches = [ ];
    # Upstream moved from make to meson since 2020.
    nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ (with pkgs; [
      meson
      ninja
      pkg-config
    ]);
  });
in
{
  systemd.services = {
    modem-boot = {
      description = "Boot the FP4 modem remoteproc";
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = "${pkgs.bash}/bin/sh -c 'for i in $(seq 1 30); do for r in /sys/class/remoteproc/remoteproc*; do [ \"$(cat $r/name 2>/dev/null)\" = modem ] && { echo start > $r/state; exit 0; }; done; sleep 2; done; exit 1'";
      };
    };

    qrtr-ns = {
      description = "Qualcomm IPC router name service";
      wantedBy = [ "multi-user.target" ];
      after = [ "modem-boot.service" ];
      serviceConfig = {
        ExecStart = "${qrtr-new}/bin/qrtr-ns";
        Restart = "on-failure";
      };
    };

    rmtfs = {
      description = "Qualcomm remote filesystem service";
      wantedBy = [ "multi-user.target" ];
      after = [ "qrtr-ns.service" ];
      unitConfig.ConditionPathExists = "/dev/qcom_rmtfs_mem1";
      serviceConfig = {
        ExecStart = "${rmtfs-new}/bin/rmtfs -r -P -s";
        Restart = "always";
        RestartSec = 1;
      };
    };

    tqftpserv = {
      description = "Qualcomm trusted filesystem proxy";
      wantedBy = [ "multi-user.target" ];
      after = [ "qrtr-ns.service" "modem-boot.service" ];
      serviceConfig = {
        ExecStart = "${tqftpserv-new}/bin/tqftpserv";
        Restart = "on-failure";
      };
    };
  };

  environment.systemPackages = with pkgs; [
    qrtr-new
    rmtfs-new
    tqftpserv-new
  ];
}
