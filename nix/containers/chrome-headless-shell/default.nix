{
  chrome-headless-shell,
  containerTools,
}:
containerTools.buildLayeredImage {
  imports = [
    containerTools.mixins.catatonit
    containerTools.mixins.tmpHome
  ];

  package = chrome-headless-shell;
  category = "utilities";
  description = "Minimal headless Chromium (Chrome for Testing) with DevTools Protocol (CDP)";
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
  smokeTest = {
    http = {
      port = 9222;
      path = "/json/version";
    };
    expectedStopExitCodes = [
      0
      143
    ];
  };
}
