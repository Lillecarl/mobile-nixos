{ mobile-nixos
, fetchFromGitHub
, lib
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

  # Nura builds this fork with LLVM=1; Mobile NixOS builds with GCC.
  # If the build trips on new-compiler warnings, set this to true.
  enableRemovingWerror = false;
}
