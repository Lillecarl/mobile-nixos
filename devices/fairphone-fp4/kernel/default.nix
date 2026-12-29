{ mobile-nixos
, fetchFromGitHub
, lib
, python3
, ...
}:

mobile-nixos.kernel-builder {
  version = "7.2.0";

  # Reference kernel: Nura (postmarketOS) `linux-postmarketos-qcom-sm6350`
  # (Mainline fork for SM6350/SM7225, maintainer Luca Weiss).
  # https://github.com/sm6350-mainline/linux @ v7.2.0-sm6350
  src = fetchFromGitHub {
    owner = "sm6350-mainline";
    repo = "linux";
    rev = "v7.2.0-sm6350";
    # Pinned from the builder's own fetch (`got:`). Replicated locally from
    # a git checkout first, but macOS case-insensitive /tmp folded ~6k
    # files, so the authoritative value is the builder's.
    hash = "sha256-pgVa9vgAe/PmXAPUcBQGfCtG+k/dZpcm3UDbH8rOTeg=";
  };

  # Pristine copy of Nura's config-postmarketos-qcom-sm6350.aarch64.
  # Refresh with `bin/kernel-normalize-config fairphone-fp4` once it builds.
  configfile = ./config.aarch64;

  # Matches Nura: modular build. `msm` and `panel-himax-hx83112a` are pulled
  # into stage-1 via `mobile.boot.stage-1.kernel.modules` (see ../default.nix),
  # mirroring Nura's `modules-initfs`.
  isModular = true;
  isCompressed = "gz";

  # The front imx576 streams BGGR data but is labeled RGGB (orange
  # renders blue); correct the label. Verified visually on-device.
  # 0003 resets retained GPI channel state at bring-up after kexec.
  # No GPI shutdown hook: kexec -e never runs .shutdown, and on reboot
  # an unconditional quiesce times out 250 ms per idle channel command.
  # 0004 resets himax's sticky bus-error counter on each probe, so a
  # failed early boot probe does not doom later re-probes.
  # 0005 tolerates the rmtfs TZ re-assign rejection across kexec (stage-0
  # already shared the region; TZ rejects identical re-assign with EINVAL).
  # 0006 defers the himax probe until the TDDI answers: touch NACKs
  # until the DSI panel driver has initialised the shared chip.
  patches = [
    ./0001-media-i2c-imx576-report-SBGGR10-bayer-order.patch
    ./0003-dma-qcom-gpi-reset-retained-state-at-bringup.patch
    ./0004-input-himax-reset-sticky-error-counter-on-probe.patch
    ./0005-soc-qcom-rmtfs-tolerate-kexec-reassign.patch
    ./0006-input-himax-defer-probe-until-the-panel-is-up.patch
    # Upstream 0c569e22020f (7.3-rc1): every ADC_TM thermal zone reads
    # -EINVAL without it, so the board thermistors are all disabled.
    ./0007-thermal-qcom-spmi-adc-tm5-drop-IIO_VAL_INT-check.patch
    # Camera LDOs keep the PMIC's previous voltage unless pinned; L5P
    # at 1.8 V leaves the main rear sensor streaming black.
    ./0008-arm64-dts-fp4-pin-camera-ldo-voltages.patch
    ./0009-clk-qcom-gcc-sm6350-skip-camera-axi-halt-check.patch
    # ST21NFCD NFC. The chip speaks raw NCI 2.0, and stock st-nci
    # always adds NDLC framing. From sm6350-mainline/linux PR #14
    # (Kristian Brox's v4 series plus FP4 fixes), unmerged as of
    # 2026-10-11. Drop these once the fork carries them.
    ./0010-nfc-st-nci-add-raw-NCI-path-for-ST21NFCD.patch
    ./0011-arm64-dts-qcom-sm7225-fairphone-fp4-add-NFC.patch
    ./0012-nfc-st-nci-map-proprietary-RF-0x90-to-MIFARE.patch
    ./0013-nfc-st-nci-restart-the-reference-clock-on-power-up.patch
    ./0014-nfc-st-nci-treat-the-idle-0x7e-read-as-no-data.patch
    # Stage-0 kexecs with kexec_file_load, which on arm64 takes no DTB.
    # This reads the next DTB from "kexec.dtb=<path>" instead.
    ./0015-arm64-kexec_file-take-the-next-DTB-from-the-cmdline.patch
    # Microphones: sm6350-mainline/linux PR #11, unmerged as of
    # 2026-10-11, with the FP4 mic bias routing from downstream.
    ./0016-arm64-dts-qcom-sm6350-fp4-add-the-WCD9380-capture-path.patch
    ./0017-usb-typec-qcom-pmic-typec-log-tx_sig-at-debug-level.patch
    ./0018-ASoC-qcom-q6afe-keep-the-LPASS-core-HW-vote-handle.patch
    ./0019-ASoC-qcom-q6asm-capture-24-bit-PCM-in-32-bit-words.patch
    ./0020-ASoC-qcom-sm8250-pin-the-codec-DMA-backends-to-S24_LE.patch
    ./0021-ASoC-qcom-q6dsp-lpass-clocks-link-the-clock-consumers.patch
    ./0022-soundwire-qcom-take-the-interrupt-trigger-type-from-DT.patch
    ./0023-misc-fastrpc-resume-an-interrupted-invoke-instead-of-resending-it.patch
    ./0024-ASoC-codecs-lpass-macro-disable-runtime-PM-on-unbind.patch
    ./0025-soundwire-qcom-keep-runtime-PM-sane-across-a-rebind.patch
    ./0026-ASoC-codecs-wcd938x-reset-the-codec-when-its-peripherals-go.patch
    ./0027-net-qrtr-smd-open-the-channel-after-the-endpoint-is-ready.patch
    ./0028-rpmsg-glink-set-up-the-endpoint-before-opening-the-channel.patch
    # Speaker amplifier DSP path, step by step (fp4-nixos todo/sound.md).
    # The shell prober that lived in a q6afe debugfs file is gone; only
    # the in-kernel parameter and topology paths remain.
    ./0029-ASoC-qcom-q6afe-read-and-write-module-parameters-on-a-port.patch
    ./0031-ASoC-qcom-q6core-register-custom-topologies.patch
    ./0032-ASoC-qcom-q6afe-start-a-port-with-a-topology-from-DT.patch
    ./0033-ASoC-codecs-aw882xx-reach-the-DSP-module-through-q6afe.patch
    ./0034-arm64-dts-qcom-sm7225-fairphone-fp4-run-the-speaker-topology.patch
    ./0035-power-reset-reboot-mode-do-not-remove-another-driver-s-sysfs-device.patch
    ./0036-drm-msm-dsi-allow-a-zero-DSI-10nm-PLL-divider-on-recalc.patch
    ./0037-misc-fastrpc-defer-the-compute-cb-probe-until-the-channel-exists.patch
    ./0038-ASoC-codecs-aw882xx-report-a-stopped-DSP-module-as-disabled.patch
    # Call audio: sc7280-mainline/linux PR #35 (the FP5's q6voice drivers,
    # merged 2026-09-18), without its FP5/kodiak DT, aw88261, defconfig and
    # q6core topology commits; 0031 already registers the topologies, under
    # the same function name.
    ./0039-ASoC-qdsp6-q6voice-call-audio-from-sc7280-mainline.patch
    ./0040-arm64-dts-qcom-sm6350-fp4-add-q6voice-nodes.patch
    ./0041-arm64-dts-qcom-fp4-throttle-the-big-cores-on-the-skin-zone.patch
    # /dev/nciN hands the NFC controller to a userspace NCI stack, such as
    # Android's libnfc-nci under Waydroid. 0043 stops the ST21NFCD going
    # silent after a few raw open and close cycles.
    ./0042-nfc-nci-add-a-raw-device-for-userspace-NCI-stacks.patch
    ./0043-nfc-st-nci-keep-the-IRQ-unmasked-across-a-raw-power-cycle.patch
    # charge_behaviour on the charger: inhibit-charge stops charging the
    # battery and keeps the phone on the charger, for a charge limit.
    ./0044-power-supply-qcom_smbx-add-charge_behaviour-support.patch
    ./0045-arm64-dts-qcom-sm7225-fairphone-fp4-sink-9V-over-USB-PD.patch
    # The charger follows the PD contract: adapter allowance, input
    # current, and a charge current userspace lowers when hot.
    ./0046-power-supply-qcom_smbx-follow-the-USB-PD-contract.patch
    ./0047-arm64-dts-qcom-sm7225-fairphone-fp4-charger-follows-the-Type-C-port.patch
    ./0048-power-supply-qcom_qg-report-no-data-before-the-first-average.patch
    # A rumble's magnitude sets the vibration's strength.
    ./0049-Input-aw8695-haptics-scale-the-drive-by-the-rumble-magnitude.patch
    # The FP4's QG is the 10 A part: its current counts double per bit.
    ./0050-power-supply-qcom_qg-scale-the-current-by-the-QG-subtype.patch
    ./0051-power-supply-qcom_qg-no-error-for-capacity-before-the-first-average.patch
    # The float voltage in SMB5's own steps: the SMB2 steps asked 4.82 V.
    ./0052-power-supply-qcom_smbx-SMB5-float-voltage-encoding.patch
    ./0053-power-supply-qcom_smbx-writable-float-voltage.patch
    # A status change sends a uevent.
    ./0054-power-supply-qcom_smbx-report-charger-state-changes-on-PM7250B.patch
    # VBUS read through the ADC's 1/16 channel, not scaled again.
    ./0055-power-supply-qcom_smbx-do-not-scale-VBUS-twice-on-SMB5.patch
    # A cached cluster state of 2 read back as 1: AOSS sleep never ran.
    ./0056-pmdomain-governor-cache-the-state-index-as-an-index.patch
    # Ship mode for storage: armed by a charger attribute, set at power-off.
    ./0057-power-supply-qcom_smbx-arm-ship-mode-for-the-next-power-off.patch
  ];

  # Nura builds this fork with LLVM=1; Mobile NixOS builds with GCC.
  # If the build trips on new-compiler warnings, set this to true.
  enableRemovingWerror = false;

  # The msm DRM headers are generated by a python3 script.
  nativeBuildInputs = [ python3 ];
}
