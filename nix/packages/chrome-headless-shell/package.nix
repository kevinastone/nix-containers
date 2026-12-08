{
  lib,
  stdenv,
  playwright-driver,
  runCommand,
}:
let
  archDirs = {
    x86_64-linux = "chrome-headless-shell-linux64";
    aarch64-linux = "chrome-headless-shell-linux-arm64";
  };
  archDir = archDirs.${stdenv.hostPlatform.system} or null;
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
      platforms = builtins.attrNames archDirs;
    };
  }
  (
    if archDir == null then
      ''
        echo "Unsupported system: ${stdenv.hostPlatform.system}" >&2
        exit 1
      ''
    else
      ''
        mkdir -p "$out/bin"
        ln -s "${unwrapped}/${archDir}/chrome-headless-shell" "$out/bin/chrome-headless-shell"
      ''
  )
