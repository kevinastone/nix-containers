{
  lib,
  stdenv,
  fetchFromGitHub,
  autoPatchelfHook,
  bun,
  callPackage,
  curl,
  ffmpeg-headless,
  git,
  liberation_ttf,
  makeBinaryWrapper,
  makeFontsConf,
  nix-update,
  trawl-peek,
  which,
  writableTmpDirAsHomeHook,
  writeNuApplication,
  xorg-server,
}:
let
  sources = lib.importJSON ./sources.json;

  trawlSrc = fetchFromGitHub {
    owner = "germondai";
    repo = "trawl";
    tag = "v${sources.version}";
    hash = sources.srcHash;
  };

  wafmeow = callPackage ./wafmeow.nix { inherit trawlSrc sources; };
  powsolve = callPackage ./powsolve.nix { inherit trawlSrc sources; };
  camoufox = callPackage ./camoufox.nix { inherit trawlSrc sources; };
  trawlDeps = callPackage ./trawl-deps.nix { inherit trawlSrc sources; };

  fontsConf = makeFontsConf {
    fontDirectories = [ liberation_ttf ];
  };

  updateScript = writeNuApplication {
    name = "update-trawl";
    file = ./update.nu;
    includes = [ ../../modules/scripts/lib.nu ];
    runtimeInputs = [
      curl
      git
      nix-update
    ];
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "trawl";
  inherit (sources) version;
  src = trawlSrc;

  nativeBuildInputs = [
    autoPatchelfHook
    bun
    makeBinaryWrapper
    writableTmpDirAsHomeHook
  ];

  buildInputs = [
    stdenv.cc.cc.lib
  ];

  dontConfigure = true;
  dontBuild = true;
  # Keep traced JS/MJS scripts inside node_modules untouched (no unexpected interpreter refs).
  dontPatchShebangs = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/share/trawl" "$out/share/licenses/trawl" "$out/opt" "$out/bin"

    # Assemble lean TRAWL API workspace matching upstream apps/api/Dockerfile.
    cp package.json "$out/share/trawl/"
    for dir in packages/types packages/browser packages/tiers apps/api; do
      mkdir -p "$out/share/trawl/$(dirname "$dir")"
      cp -r "$dir" "$out/share/trawl/$dir"
    done
    install -m 0644 LICENSE "$out/share/licenses/trawl/LICENSE"
    chmod -R u+w "$out/share/trawl"

    # Copy target-platform production node_modules and restore owner write bits
    # (`cp -a` preserves /nix/store read-only modes) so autoPatchelfHook/strip
    # can patch native .node ELFs in-place during fixupPhase.
    cp -a "${trawlDeps}/node_modules" "$out/share/trawl/node_modules"
    chmod -R u+w "$out/share/trawl/node_modules"

    # Expose /opt/* symlinks in the image rootfs matching upstream helper paths.
    ln -s "${camoufox}" "$out/opt/camoufox"
    ln -s "${powsolve}" "$out/opt/powsolve"
    ln -s "${wafmeow}" "$out/opt/trawl-waf"

    makeBinaryWrapper "${lib.getExe bun}" "$out/bin/trawl" \
      --chdir "$out/share/trawl" \
      --add-flags "run" \
      --add-flags "apps/api/src/index.ts" \
      --prefix PATH : "${
        lib.makeBinPath [
          bun
          ffmpeg-headless
          which
          xorg-server
        ]
      }" \
      --set-default CAMOUFOX_INSTALL_DIR "${camoufox}" \
      --set-default POWSOLVE_LIB "${powsolve}/libpowsolve.so" \
      --set-default WAFMEOW_PATH "${wafmeow}/trawl-waf" \
      --set-default FONTCONFIG_FILE "${fontsConf}"

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    export XDG_CACHE_HOME="$TMPDIR/check-cache"
    export CAMOUFOX_INSTALL_DIR="${camoufox}"
    export POWSOLVE_LIB="${powsolve}/libpowsolve.so"
    export WAFMEOW_PATH="${wafmeow}/trawl-waf"
    export FONTCONFIG_FILE="${fontsConf}"
    mkdir -p "$XDG_CACHE_HOME"

    (
      cd "$out/share/trawl"

      # 1. Validate baked GeoLite2-City database offline.
      bun -e 'import maxmind from "maxmind"; const db = await maxmind.open(process.env.CAMOUFOX_INSTALL_DIR + "/GeoLite2-City.mmdb"); if (db.metadata.databaseType !== "GeoLite2-City") throw new Error("Expected GeoLite2-City")'

      # 2. Validate camoufox-js resolves the baked Camoufox executable and uBlock Origin addon offline.
      bun -e 'import { launchOptions } from "camoufox-js"; const opts = await launchOptions({ headless: true, geoip: false, i_know_what_im_doing: true }); if (!opts.executablePath.startsWith(process.env.CAMOUFOX_INSTALL_DIR + "/")) throw new Error("Expected bundled Camoufox executable")'

      # 3. Validate native Tier 1 TLS transport (node-wreq) for this architecture.
      TIER1_TRANSPORT=wreq bun -e 'import { verifyTier1Transport } from "./packages/tiers/src/utils/tier1Transport"; await verifyTier1Transport()'

      # 4. Validate native Rust proof-of-work library ABI.
      bun -e 'import { verifyNativePow } from "./packages/tiers/src/utils/nativePow"; await verifyNativePow()'
    )

    runHook postInstallCheck
  '';

  passthru = {
    inherit
      camoufox
      fontsConf
      powsolve
      trawlSrc
      updateScript
      wafmeow
      ;
    tests = {
      peek = trawl-peek.override {
        trawl = finalAttrs.finalPackage;
      };
    };
  };

  meta = {
    description = "Self-hosted browser scraping engine and FlareSolverr alternative built on Camoufox";
    homepage = "https://github.com/germondai/trawl";
    license = lib.licenses.agpl3Only;
    mainProgram = "trawl";
    platforms = lib.platforms.linux;
  };
})
