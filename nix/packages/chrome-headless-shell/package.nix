{
  lib,
  stdenv,
  playwright-driver,
  runCommand,
}:
let
  archDir =
    {
      x86_64-linux = "chrome-headless-shell-linux64";
      aarch64-linux = "chrome-headless-shell-linux-arm64";
    }
    .${stdenv.hostPlatform.system} or (throw "Unsupported system: ${stdenv.hostPlatform.system}");
  unwrapped = playwright-driver.components.chromium-headless-shell;
  version = playwright-driver.browsersJSON.chromium-headless-shell.browserVersion;
in
runCommand "chrome-headless-shell-${version}"
  {
    inherit version;
    meta = {
      description = "Chrome Headless Shell from Playwright's Chrome for Testing build";
      homepage = "https://developer.chrome.com/docs/chromium/chrome-for-testing";
      license = lib.licenses.bsd3;
      mainProgram = "chrome-headless-shell";
      platforms = [
        "x86_64-linux"
        "aarch64-linux"
      ];
    };
  }
  ''
    mkdir -p "$out/bin"
    ln -s "${unwrapped}/${archDir}/chrome-headless-shell" "$out/bin/chrome-headless-shell"
  ''
