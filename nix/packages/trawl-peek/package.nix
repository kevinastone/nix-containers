{
  lib,
  stdenv,
  fetchFromGitHub,
  bun,
  callPackage,
  conftest,
  ffmpeg-headless,
  jq,
  makeBinaryWrapper,
  nix-update-script,
  which,
  writableTmpDirAsHomeHook,
  xorg-server,
  trawl,
}:
let
  ztoOcr = callPackage ./zto-ocr.nix { };
in
stdenv.mkDerivation {
  pname = "trawl-peek";
  # Tracks plhery/universal-parcel-scraper's `main` branch (carrier helpers in `trawl/`).
  # Maintained via `update-packages.yaml` using `nix-update --version=branch`.
  version = "0-unstable-2026-12-06";

  src = fetchFromGitHub {
    owner = "plhery";
    repo = "universal-parcel-scraper";
    rev = "54f7054436234c254422f289f9f4d522e42d7955";
    hash = "sha256-rPEV53zeukEjdAe9hSqtP8OzUDmYompcbP2fC4UauMw=";
  };

  nativeBuildInputs = [
    bun
    conftest
    jq
    makeBinaryWrapper
    writableTmpDirAsHomeHook
  ];

  dontConfigure = true;
  dontBuild = true;
  dontPatchShebangs = true;

  installPhase = ''
    runHook preInstall

    conftest parse --parser dockerfile trawl/Dockerfile > "$TMPDIR/dockerfile.json"

    # Guard against version skew between base trawl and universal-parcel-scraper's trawl/Dockerfile.
    jq -e --arg ver "${trawl.version}" '
      [.[0][] | select(.Cmd == "from") | .Value[0]]
      | any(test("^ghcr\\.io/germondai/trawl:" + ($ver | gsub("\\."; "\\.")) + "(@|$)"))
    ' "$TMPDIR/dockerfile.json" > /dev/null || {
      echo "ERROR: trawl/Dockerfile does not target base trawl version ${trawl.version}:" >&2
      jq -r '.[0][] | select(.Cmd == "from") | .Value[0]' "$TMPDIR/dockerfile.json" >&2
      exit 1
    }

    mkdir -p "$out/share/trawl" "$out/opt" "$out/bin"

    # Copy TRAWL TypeScript sources from base trawl and symlink node_modules so
    # native dependencies and OCI layers are shared without duplication.
    cp "${trawl}/share/trawl/package.json" "$out/share/trawl/"
    for dir in packages apps; do
      cp -r "${trawl}/share/trawl/$dir" "$out/share/trawl/$dir"
    done
    chmod -R u+w "$out/share/trawl"
    ln -s "${trawl}/share/trawl/node_modules" "$out/share/trawl/node_modules"

    # Copy every carrier helper copied into /app/ by universal-parcel-scraper's trawl/Dockerfile,
    # failing loudly if an unexpected flag (such as --from=...) or multi-source COPY appears upstream.
    jq -j '
      .[0][]
      | select(.Cmd == "copy" and (.Value[-1] | startswith("/app/")))
      | (
          (.Flags // [])[]
          | select(test("^--(link|chmod=)") | not)
          | error("unsupported COPY flag in trawl/Dockerfile: \(.)")
        ),
        (
          if (.Value | length) != 2 then
            error("unsupported multi-source COPY in trawl/Dockerfile: \(.Value | join(" "))")
          else
            "\(.Value[0])\u0000\(.Value[1] | ltrimstr("/app/"))\u0000"
          end
        )
    ' "$TMPDIR/dockerfile.json" > "$TMPDIR/copy-entries.nul"

    copied=0
    while IFS= read -r -d "" src_file && IFS= read -r -d "" rel_dst; do
      if [ -z "$rel_dst" ] || [[ "$rel_dst" == */ ]]; then
        rel_dst="$rel_dst$(basename "$src_file")"
      fi
      install -Dm 0644 "trawl/$src_file" "$out/share/trawl/$rel_dst"
      copied=$((copied + 1))
    done < "$TMPDIR/copy-entries.nul"

    if [ "$copied" -eq 0 ]; then
      echo "ERROR: no /app/ COPY directives found in trawl/Dockerfile" >&2
      exit 1
    fi

    test -f "$out/share/trawl/packages/tiers/src/utils/usps-tracking.mjs"
    test -f "$out/share/trawl/apps/api/src/tier-failure-log.mjs"

    # Apply upstream tracking-capture and carrier-helper patches via install.mjs,
    # anchoring path rewrites to JS string delimiters so URL paths are never altered.
    sed \
      -e "s|'/app/|'$out/share/trawl/|g" \
      -e "s|\"/app/|\"$out/share/trawl/|g" \
      -e "s|\`/app/|\`$out/share/trawl/|g" \
      -e "s|'/usr/share/common-licenses/AGPL-3.0'|'${trawl.trawlSrc}/LICENSE'|g" \
      -e "s|'/usr/share/licenses/trawl'|'$out/share/licenses/trawl'|g" \
      -e "s|'/usr/share/licenses/trawl/LICENSE'|'$out/share/licenses/trawl/LICENSE'|g" \
      trawl/install.mjs > "$TMPDIR/install-tracking-capture.mjs"
    bun "$TMPDIR/install-tracking-capture.mjs"

    # Expose /opt/* symlinks in the image rootfs matching upstream helper paths.
    ln -s "${trawl.camoufox}" "$out/opt/camoufox"
    ln -s "${trawl.powsolve}" "$out/opt/powsolve"
    ln -s "${trawl.wafmeow}" "$out/opt/trawl-waf"
    ln -s "${ztoOcr.pythonEnv}" "$out/opt/zto-ocr"
    ln -s "${ztoOcr.recaptchaImage}" "$out/opt/recaptcha-image"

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
      --set-default CAMOUFOX_INSTALL_DIR "${trawl.camoufox}" \
      --set-default POWSOLVE_LIB "${trawl.powsolve}/libpowsolve.so" \
      --set-default WAFMEOW_PATH "${trawl.wafmeow}/trawl-waf" \
      --set-default FONTCONFIG_FILE "${trawl.fontsConf}" \
      --set-default LOG_LEVEL "warn" \
      --set-default BROWSER_BLOCK_ADS "false"

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
        runHook preInstallCheck

        export XDG_CACHE_HOME="$TMPDIR/check-cache"
        export CAMOUFOX_INSTALL_DIR="${trawl.camoufox}"
        export POWSOLVE_LIB="${trawl.powsolve}/libpowsolve.so"
        export WAFMEOW_PATH="${trawl.wafmeow}/trawl-waf"
        export FONTCONFIG_FILE="${trawl.fontsConf}"
        mkdir -p "$XDG_CACHE_HOME"

        # Verify patched TRAWL API module tree resolves cleanly with symlinked node_modules.
        (
          cd "$out/share/trawl"
          bun -e 'import { createApiApp } from "./apps/api/src/app"; if (typeof createApiApp !== "function") throw new Error("createApiApp missing")'
          bun -e 'import { attachTrackingCapture } from "./packages/tiers/src/utils/tracking-capture.mjs"; if (typeof attachTrackingCapture !== "function") throw new Error("attachTrackingCapture missing")'
        )

        # Assert Stage 1 (AS zto-ocr) Python dependencies and YOLOX-M model path in trawl/Dockerfile
        # remain satisfied by zto-ocr.nix.
        "$out/opt/zto-ocr/bin/python" -c '
    import importlib.metadata, json, re, shlex, sys
    ast = json.load(open(sys.argv[1]))[0]
    runs = [cmd["Value"][0] for cmd in ast if cmd.get("Cmd") == "run" and cmd.get("Value")]
    assert any("/opt/recaptcha-image/yolox_m.onnx" in r for r in runs), "yolox_m.onnx missing from trawl/Dockerfile"
    reqs = []
    for r in runs:
        for m in re.finditer(r"/opt/zto-ocr/bin/pip\s+install\b([^&\n]+)", r):
            for tok in shlex.split(m.group(1)):
                if tok.startswith("-"):
                    continue
                name = re.split(r"[=<>!~;\[]", tok, maxsplit=1)[0].strip()
                if name:
                    reqs.append(name)
    assert reqs, "Failed to parse pip packages from trawl/Dockerfile"
    for name in reqs:
        importlib.metadata.distribution(name)
    ' "$TMPDIR/dockerfile.json"

        # Validate Python OCR/ONNX runtime and YOLOX-M model load offline.
        "$out/opt/zto-ocr/bin/python" -c 'import ddddocr, rapidocr_onnxruntime, cv2, onnxruntime; onnxruntime.InferenceSession("'"$out"'/opt/recaptcha-image/yolox_m.onnx")'

        runHook postInstallCheck
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version=branch"
      "--build"
    ];
  };

  meta = {
    description = "TRAWL browser scraping engine extended with universal-parcel-scraper carrier helpers and OCR solvers";
    homepage = "https://github.com/plhery/universal-parcel-scraper";
    license = lib.licenses.agpl3Only;
    mainProgram = "trawl";
    platforms = lib.platforms.linux;
  };
}
