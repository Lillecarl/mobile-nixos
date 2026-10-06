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
    # Tree hash replicated from a git checkout (codeload serves `git
    # archive` output; the repo carries no export attributes, so the trees
    # match). A wrong hash fails fast here with the correct `got:` value.
    hash = "sha256-1jB2uhzA2Lc1H3tEu7H74KnpVfAU2NDYJp62txq49PE=";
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
