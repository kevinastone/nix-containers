{
  bun,
  containerTools,
  ffmpeg-headless,
  trawl,
  which,
  xorg-server,
}:
containerTools.buildLayeredImage {
  # Xvfb compiles XKB keymaps via /bin/sh when headful virtual display mode is enabled.
  # Run catatonit as PID 1 to reap orphaned Camoufox/Xvfb child processes.
  imports = [
    containerTools.mixins.catatonit
    containerTools.mixins.shell
    containerTools.mixins.tmpHome
  ];
  name = "trawl";
  package = trawl;
  category = "utilities";
  description = "Self-hosted browser scraping engine and FlareSolverr alternative built on Camoufox";
  contents = [
    bun
    ffmpeg-headless
    which
    xorg-server
  ];
  config = {
    WorkingDir = "${trawl}/share/trawl";
    Env = [
      "CAMOUFOX_INSTALL_DIR=/opt/camoufox"
      "POWSOLVE_LIB=/opt/powsolve/libpowsolve.so"
      "WAFMEOW_PATH=/opt/trawl-waf/trawl-waf"
      "FONTCONFIG_FILE=${trawl.fontsConf}"
      # Upstream TRAWL Bun runtime knobs (runtime-neutral memory/startup optimizations).
      "BUN_DISABLE_CJS=1"
      "BUN_DEBUG=0"
      "BUN_DISABLE_SOURCEMAPS=1"
      "BUN_HTTP_KEEPALIVE=0"
      "BUN_AGENT_DISABLE=1"
      "BUN_INSPECT=0"
      "BUN_LOCKFILE_MIGRATION=false"
      "MIMALLOC_PURGE_DELAY=0"
      "NODE_NO_WARNINGS=1"
    ];
    ExposedPorts = {
      "8191/tcp" = { };
    };
  };
  structureTest = ./structure-test.yaml;

  variants.peek = ./peek;
}
