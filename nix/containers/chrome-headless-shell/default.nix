{
  lib,
  stdenv,
  callPackage,
  catatonit,
  containerTools,
  curlMinimal,
}:
let
  chrome-headless-shell = callPackage ./chrome-headless-shell.nix { };
in
containerTools.buildLayeredImage {
  name = "chrome-headless-shell";
  tag = chrome-headless-shell.version;
  category = "utilities";
  description = "Minimal headless Chromium (Chrome for Testing) with DevTools Protocol (CDP)";
  licenses = chrome-headless-shell.meta.license;
  contents = [
    chrome-headless-shell
    curlMinimal
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [ catatonit ];
  config = {
    # Run catatonit as PID 1 to reap orphaned Chromium renderer/GPU helper processes.
    Entrypoint = [
      "/bin/catatonit"
      "--"
      (lib.getExe chrome-headless-shell)
    ];
    Cmd = [
      "--no-sandbox"
      "--use-gl=angle"
      "--use-angle=swiftshader"
      "--remote-debugging-port=9222"
      "--user-data-dir=/tmp/chrome"
    ];
    Env = [
      "HOME=/tmp"
      "XDG_CACHE_HOME=/tmp/.cache"
      "XDG_CONFIG_HOME=/tmp/.config"
    ];
    ExposedPorts = {
      "9222/tcp" = { };
    };
  };
  structureTest = ./structure-test.yaml;
  meta.platforms = chrome-headless-shell.meta.platforms;
}
