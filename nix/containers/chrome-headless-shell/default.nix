{
  lib,
  chrome-headless-shell,
  containerTools,
  curlMinimal,
}:
containerTools.buildLayeredImage {
  imports = [ containerTools.mixins.catatonit ];

  name = "chrome-headless-shell";
  tag = chrome-headless-shell.version;
  category = "utilities";
  description = "Minimal headless Chromium (Chrome for Testing) with DevTools Protocol (CDP)";
  licenses = chrome-headless-shell.meta.license;
  contents = [
    chrome-headless-shell
    curlMinimal
  ];
  catatonit.command = [ (lib.getExe chrome-headless-shell) ];
  config = {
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
