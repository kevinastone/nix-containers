{
  lib,
  stdenv,
  callPackage,
  catatonit,
  containerTools,
  postgresql,
  writeNuApplication,
}:
let
  chrome-headless-shell = callPackage ./chrome-headless-shell.nix { };
  peek = callPackage ./peek.nix { };

  peek-migrate = writeNuApplication {
    name = "peek-migrate";
    file = ./migrate.nu;
    runtimeInputs = [ postgresql ];
  };
in
containerTools.buildLayeredImage {
  name = "peek";
  package = peek;
  category = "utilities";
  description = "Self-hosted parcel and delivery tracker with runtime auth config and migration runner";
  contents = [
    chrome-headless-shell
    peek-migrate
    postgresql
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [ catatonit ];
  config = {
    # Peek spawns headless Chromium processes for parcel scraping; run catatonit
    # as PID 1 to reap orphaned browser helper processes (mirroring upstream's tini).
    Entrypoint = [
      "/bin/catatonit"
      "--"
      (lib.getExe peek)
    ];
    Env = [
      "NODE_ENV=production"
      "NEXT_TELEMETRY_DISABLED=1"
      "HOSTNAME=0.0.0.0"
      "PORT=3000"
      "TRACKING_CHROMIUM_PATH=${lib.getExe chrome-headless-shell}"
      "HOME=/tmp"
      "XDG_CACHE_HOME=/tmp/.cache"
      "XDG_CONFIG_HOME=/tmp/.config"
    ];
    ExposedPorts = {
      "3000/tcp" = { };
    };
  };
  structureTest = ./structure-test.yaml;
  meta.platforms = lib.platforms.linux;
}
