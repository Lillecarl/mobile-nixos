{ lib
, stdenv
, fetchzip
}:

# Reference: Nura (postmarketOS) `firmware-fairphone-fp4`
# (https://github.com/FairBlobs/FP4-firmware), commit
# 222756885ff5eb24ee89684ef8cfe860a45a54ec. Install paths mirror that
# package, which match the firmware-name paths in the upstream
# sm7225-fairphone-fp4 device tree.
#
# The repo ships split PIL images (.mdt + .bXX); the device tree asks for
# squashed .mbn singles, so they are rebuilt here with pil-squasher
# (BSD-3-Clause, Linaro; vendored from
# https://github.com/andersson/pil-squasher), exactly like Nura does.
stdenv.mkDerivation {
  pname = "fairphone-fp4-firmware";
  version = "20240313";

  src = fetchzip {
    url = "https://github.com/FairBlobs/FP4-firmware/archive/222756885ff5eb24ee89684ef8cfe860a45a54ec.tar.gz";
    # Tree hash replicated from a git checkout (codeload serves `git
    # archive` output; the repo carries no export attributes, so the trees
    # match). A wrong hash fails fast here with the correct `got:` value.
    hash = "sha256-ANbMpRurzYhkeXiqP0JMWByZG0Q0qLiywbX/mX3c890=";
  };

  # Blobs: never strip or patchelf firmware images.
  dontStrip = true;
  dontPatchELF = true;

  # Ships OEM blobs; redistributability unknown.
  meta.license = lib.licenses.unfree;

  buildPhase = ''
    cp ${./pil-squasher.c} pil-squasher.c
    patch -p1 < ${./pil-squasher-glibc-progname.patch}
    $CC -O2 -Wall -o pil-squasher pil-squasher.c
  '';

  installPhase = ''
    fw=$out/lib/firmware
    devfw=$fw/qcom/sm7225/fairphone4
    mkdir -p $devfw $fw/qca $fw/postmarketos
    mkdir -p $out/usr/share/qcom/sm7225/Fairphone

    # Squashed singles the device tree asks for by name.
    ./pil-squasher $devfw/adsp.mbn $src/adsp.mdt
    ./pil-squasher $devfw/cdsp.mbn $src/cdsp.mdt
    ./pil-squasher $devfw/a615_zap.mbn $src/a615_zap.mdt
    ./pil-squasher $devfw/lagoon_ipa_fws.mbn $src/lagoon_ipa_fws.mdt
    mv $devfw/lagoon_ipa_fws.mbn $devfw/ipa_fws.mbn
    ./pil-squasher $devfw/modem.mbn $src/modem.mdt
    ./pil-squasher $devfw/venus.mbn $src/venus.mdt

    install -Dm644 $src/a619_gmu.bin -t $fw/qcom/

    install -Dm644 $src/adsp*.jsn -t $devfw/

    install -Dm644 $src/aw882xx_monitor.bin -t $fw/postmarketos/
    install -Dm644 $src/aw882xx_spk_reg_l.bin -t $fw/postmarketos/
    install -Dm644 $src/aw882xx_spk_reg_r.bin -t $fw/postmarketos/
    # The aw882xx driver requests these by bare name at the firmware
    # root (awinic_monitor.c AW_MONITOR_FILE, aw882xx_cfg_name +
    # channel suffix); the postmarketos/ copies alone never load
    # (dmesg: Direct firmware load for aw882xx_monitor.bin failed).
    install -Dm644 $src/aw882xx_monitor.bin -t $fw/
    install -Dm644 $src/aw882xx_spk_reg_l.bin -t $fw/
    install -Dm644 $src/aw882xx_spk_reg_r.bin -t $fw/

    install -Dm644 $src/apbtfw11.tlv -t $fw/qca/
    install -Dm644 $src/apnv11.bin -t $fw/qca/

    install -Dm644 $src/cdspr.jsn -t $devfw/

    cp -r $src/hexagonfs $out/usr/share/qcom/sm7225/Fairphone/fp4
    chmod -R +w $out/usr/share/qcom/sm7225/Fairphone/fp4
    rm -r $out/usr/share/qcom/sm7225/Fairphone/fp4/acdb/
    rm -r $out/usr/share/qcom/sm7225/Fairphone/fp4/dsp/
    find $out/usr/share/qcom/sm7225/Fairphone/fp4/ -type f -exec chmod 0644 {} \;

    install -Dm644 $src/modemr.jsn $src/modemuw.jsn -t $devfw/
    cp -r $src/modem_pr/ $devfw/
    find $devfw/ -type f -exec chmod 0644 {} \;

    install -Dm644 $src/wlanmdsp.mbn -t $devfw/
  '';
}
