{
  lib,
  pkgs,
  containerTools,
  ...
}:
{
  # Peek spawns headless Chromium processes for parcel scraping; run catatonit
  # as PID 1 to reap orphaned browser helper processes (mirroring upstream's tini).
  imports = [ containerTools.mixins.catatonit ];

  config = {
    description = "Self-hosted parcel and delivery tracker with bundled headless Chromium";
    contents = lib.optionals pkgs.stdenv.hostPlatform.isLinux [
      pkgs.chrome-headless-shell
    ];
    config = {
      Env = [
        "TRACKING_CHROMIUM_PATH=${lib.getExe pkgs.chrome-headless-shell}"
      ];
    };
    structureTest = ./structure-test.yaml;
  };
}
