{
  lib,
  pkgs,
  config,
  ...
}:
let
  chrome-headless-shell = pkgs.callPackage ./chrome-headless-shell.nix { };
in
{
  config = {
    description = "Self-hosted parcel and delivery tracker with bundled headless Chromium";
    contents = [
      chrome-headless-shell
    ]
    ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.catatonit ];
    config = {
      # Peek spawns headless Chromium processes for parcel scraping; run catatonit
      # as PID 1 to reap orphaned browser helper processes (mirroring upstream's tini).
      Entrypoint = [
        "/bin/catatonit"
        "--"
        (lib.getExe config.package)
      ];
      Env = [
        "TRACKING_CHROMIUM_PATH=${lib.getExe chrome-headless-shell}"
      ];
    };
    structureTest = ./structure-test.yaml;
  };
}
