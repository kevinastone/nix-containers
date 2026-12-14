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
    # CDP intentionally binds loopback 127.0.0.1:9222 (pod-local sidecar), so
    # verify readiness via the DevTools listening log line rather than bridge NAT.
    logPattern = "DevTools listening on ws://";
    expectedStopExitCodes = [
      0
      143
    ];
  };
}
