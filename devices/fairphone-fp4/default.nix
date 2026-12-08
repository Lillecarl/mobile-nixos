{ config, lib, pkgs, ... }:

{
  imports = [ ./modem.nix ];

  mobile.device.name = "fairphone-fp4";
  mobile.device.identity = {
    name = "Fairphone 4";
    manufacturer = "Fairphone";
  };
  # New, untested port derived from Nura (postmarketOS).
  mobile.device.supportLevel = "best-effort";

  # The kernel has kexec support, and the boot image carries the stage-0
  # initrd: the recovery menu can kexec into the generation kernel, so
  # kernel iteration needs no USB host. The default fdt-forward set
  # (/memory, serial-number) plus the android cmdline forwarding is
  # enough; the static DTB already describes the reserved regions.
  mobile.quirks.supportsStage-0 = true;

  mobile.hardware = {
    soc = "qualcomm-sm7225";
    # The FP4 ships in 6 GiB and 8 GiB variants; one build boots both.
    ram = 1024 * 6;
    screen = {
      width = 1080; height = 2340;
    };
  };

  mobile.device.firmware = pkgs.callPackage ./firmware {};

  # The device firmware ships OEM blobs.
  nixpkgs.config.allowUnfree = true;

  # libcamera's simple pipeline drives CAMSS and publishes the three
  # sensors. The raw VFE/RDI capture nodes are not cameras, but the v4l2
  # monitor lists each one as "Qualcomm Camera Subsystem" next to them.
  # Match a udev property: api.v4l2.cap.* only exists after the rules ran.
  services.pipewire.wireplumber.extraConfig."50-hide-camss-raw-nodes" = {
    "monitor.v4l2.rules" = [
      {
        matches = [ { "device.product.name" = "Qualcomm Camera Subsystem"; } ];
        actions.update-props."device.disabled" = true;
      }
    ];
  };

  # The sm6350 kernel selects ARCH_HAS_PREEMPT_LAZY, which makes the
  # framework's PREEMPT_VOLUNTARY requirement unselectable. Follow Nura
  # instead: full preemption, like the reference kernel runs.
  mobile.kernel.structuredConfig = [
    (helpers: with helpers; {
      PREEMPT_VOLUNTARY = no;
      PREEMPT = yes;
    })
    # Mobile data: ModemManager links the modem's data through rmnet (mux
    # id 1 on rmnet_ipa0); without it a bearer fails with -95. Nura's
    # config leaves ETHERNET off, which hides RMNET's menu.
    (helpers: with helpers; {
      ETHERNET = yes;
      NET_VENDOR_QUALCOMM = yes;
      RMNET = module;
    })
  ];

  mobile.boot.stage-1 = {
    compression = "xz";
    kernel.package = (pkgs.callPackage ./kernel { });
    # Nura loads these from its initramfs (`modules-initfs`).
    kernel.modules = [
      "msm"
      "panel-himax-hx83112a"
    ];
    # msm is built in and asks for the Adreno SQE microcode at ~1.9s,
    # in stage-1. a630_sqe.fw comes from linux-firmware, not from the
    # device blobs; without it here the GPU only starts at first open.
    # Modems and such will pick their firmware up in stage-2.
    firmware = [
      (pkgs.runCommand "initrd-firmware-adreno-sqe" {} ''
        mkdir -p $out/lib/firmware/qcom
        cp -v ${pkgs.linux-firmware}/lib/firmware/qcom/a630_sqe.fw* $out/lib/firmware/qcom/
      '')
      # cfg80211 is built in and reads regulatory.db once, at ~3s. It does
      # not retry, so without the file here wifi stays on the world domain.
      (pkgs.runCommand "initrd-firmware-regdb" {} ''
        mkdir -p $out/lib/firmware
        cp -v ${pkgs.wireless-regdb}/lib/firmware/regulatory.db* $out/lib/firmware/
      '')
      (pkgs.runCommand "initrd-firmware" {} ''
        mkdir -p $out/lib/firmware
        cp -vrf ${config.mobile.device.firmware}/lib/firmware/* $out/lib/firmware/
        chmod -R +w $out
        # Big files, fill and break stage-1
        rm -v $out/lib/firmware/qcom/sm7225/fairphone4/modem.mbn
        rm -vrf $out/lib/firmware/qcom/sm7225/fairphone4/modem_pr
      '')
    ];
  };

  hardware.enableRedistributableFirmware = true;

  mobile.system.type = "android";
  mobile.system.android = {
    # Verified on-device: A/B slots, was on slot b when unlocked.
    ab_partitions = true;
    device_name = "FP4";
    # From Nura's `deviceinfo` for fairphone-fp4.
    bootimg.flash = {
      offset_base = "0x00000000";
      offset_kernel = "0x00008000";
      offset_ramdisk = "0x01000000";
      offset_second = "0x00000000";
      offset_tags = "0x00000100";
      pagesize = "4096";
    };
    appendDTB = [
      "dtbs/qcom/sm7225-fairphone-fp4.dtb"
    ];
  };

  mobile.usb.mode = "gadgetfs";
  # The identifiers used here serve as a compatible well-known identifier.
  mobile.usb.idVendor = lib.mkDefault "18D1"; # Google
  mobile.usb.idProduct = lib.mkDefault "D001"; # "Nexus 4"

  mobile.usb.gadgetfs.functions = {
    adb = "ffs.adb";
    mass_storage = "mass_storage.0";
    rndis = "rndis.usb0";
  };

  # Board UCM (vendored from Nura, see ./ucm/): routes MultiMedia1 at
  # the QUIN MI2S RX mixer. The conf.d alias matches this card
  # (driver sm7225, longname "Fairphone 4"). Generic database + tools
  # alongside so WirePlumber/alsa-lib resolve verbs and amixer works.
  environment.systemPackages = with pkgs; [
    alsa-ucm-conf
    (runCommand "fairphone-fp4-ucm" {} ''
      mkdir -p $out/share/alsa/ucm2/Fairphone/fp4
      mkdir -p "$out/share/alsa/ucm2/conf.d/sm7225"
      # NOTE: ./ucm store names carry a hash prefix; rename so
      # the UCM File reference and conf.d alias resolve.
      cp ${./ucm/fp4.conf} $out/share/alsa/ucm2/Fairphone/fp4/fp4.conf
      cp ${./ucm/HiFi.conf} $out/share/alsa/ucm2/Fairphone/fp4/HiFi.conf
      cp ${./ucm/VoiceCall.conf} $out/share/alsa/ucm2/Fairphone/fp4/VoiceCall.conf
      ln -s ../../Fairphone/fp4/fp4.conf "$out/share/alsa/ucm2/conf.d/sm7225/Fairphone 4.conf"
    '')
  ];
}
