{
  lib,
  pkgs,
  containerTools,
  ...
}:
let
  chrome-headless-shell = pkgs.callPackage ../../chrome-headless-shell/chrome-headless-shell.nix { };
in
{
  # Peek spawns headless Chromium processes for parcel scraping; run catatonit
  # as PID 1 to reap orphaned browser helper processes (mirroring upstream's tini).
  imports = [ containerTools.mixins.catatonit ];

  config = {
    description = "Self-hosted parcel and delivery tracker with bundled headless Chromium";
    contents = lib.optionals pkgs.stdenv.hostPlatform.isLinux [
      chrome-headless-shell
    ];
    config = {
      Env = [
        "TRACKING_CHROMIUM_PATH=${lib.getExe chrome-headless-shell}"
      ];
    };
    structureTest = ./structure-test.yaml;
  };
}
