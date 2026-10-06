{ config, lib, ... }:

let
  inherit (lib) mkOption types;
  cfg = config.mobile.boot.stage-1.bootMenu;
in
{
  options.mobile.boot.stage-1.bootMenu = {
    timeout = mkOption {
      type = types.ints.unsigned;
      default = 0;
      description = ''
        Show the generation selection menu on every boot, automatically
        booting the default generation after this many seconds.

        Selecting any GUI element stops the countdown and leaves the
        menu up for manual selection. This is for tinkerers who switch
        generations often; it adds the timeout to every boot.

        0 disables the menu: the default generation boots silently
        (upstream behavior), with the menu shown only in recovery.
      '';
    };
  };

  config.mobile.boot.stage-1.bootConfig.boot.bootMenuTimeout = cfg.timeout;
}
