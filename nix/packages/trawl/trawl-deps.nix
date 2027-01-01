{
  stdenvNoCC,
  bun,
  cacert,
  writableTmpDirAsHomeHook,
  trawlSrc,
  sources,
  bunCpu ?
    {
      x86_64-linux = "x64";
      aarch64-linux = "arm64";
    }
    .${stdenvNoCC.hostPlatform.system}
      or (throw "Unsupported system: ${stdenvNoCC.hostPlatform.system}"),
  outputHash ?
    sources.nodeModules.${stdenvNoCC.hostPlatform.system}
      or (throw "Unsupported system: ${stdenvNoCC.hostPlatform.system}"),
}:
stdenvNoCC.mkDerivation {
  pname = "trawl-node-modules-${bunCpu}";
  inherit (sources) version;
  src = trawlSrc;

  nativeBuildInputs = [
    bun
    cacert
    writableTmpDirAsHomeHook
  ];

  outputHashAlgo = "sha256";
  outputHashMode = "recursive";
  inherit outputHash;

  dontConfigure = true;
  dontFixup = true;

  buildPhase = ''
    runHook preBuild

    export BUN_INSTALL_CACHE_DIR="$TMPDIR/bun-cache"
    mkdir -p "$BUN_INSTALL_CACHE_DIR"

    bun install \
      --frozen-lockfile \
      --filter '@trawl/api' \
      --production \
      --omit=dev \
      --linker=hoisted \
      --ignore-scripts \
      --os=linux \
      --cpu=${bunCpu}

    # Strip unused platform binaries, musl builds, TypeScript dev packages, and caches.
    rm -rf \
      node_modules/.bin \
      node_modules/.cache \
      node_modules/typescript \
      node_modules/bun-types \
      node_modules/@types \
      node_modules/@typescript \
      node_modules/impit-linux-*-musl \
      node_modules/impit-darwin-* \
      node_modules/impit-win32-* \
      node_modules/@node-wreq/linux-*-musl \
      node_modules/@node-wreq/darwin-* \
      node_modules/@node-wreq/win32-* \
      node_modules/better-sqlite3/prebuilds/linuxmusl-* \
      node_modules/better-sqlite3/prebuilds/darwin-* \
      node_modules/better-sqlite3/prebuilds/win32-*

    find node_modules/better-sqlite3/prebuilds -type f ! -name "linux-${bunCpu}.node" -delete

    # Prune better-sqlite3 build sources (matching upstream Dockerfile).
    find node_modules -path '*/better-sqlite3*/deps' -prune -exec rm -rf {} +
    find node_modules -path '*/better-sqlite3*/src' -prune -exec rm -rf {} +
    find node_modules -path '*/better-sqlite3*' \( -name '*.md' -o -name '*.gyp' -o -name '*.c' -o -name '*.h' -o -name '*.map' \) -delete

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out"
    cp -a node_modules "$out/node_modules"

    runHook postInstall
  '';
}
