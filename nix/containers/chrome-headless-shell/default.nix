{
  lib,
  chrome-headless-shell,
  containerTools,
}:
containerTools.buildLayeredImage {
  imports = [
    containerTools.mixins.catatonit
    containerTools.mixins.tmpHome
  ];

  name = "chrome-headless-shell";
  tag = chrome-headless-shell.version;
  category = "utilities";
  description = "Minimal headless Chromium (Chrome for Testing) with DevTools Protocol (CDP)";
  licenses = chrome-headless-shell.meta.license;
  contents = [
    chrome-headless-shell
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
    ExposedPorts = {
      "9222/tcp" = { };
    };
  };
  structureTest = ./structure-test.yaml;
}
