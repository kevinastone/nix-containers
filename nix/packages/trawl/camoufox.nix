{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  python3,
  unzip,
  gzip,
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  atk,
  cairo,
  dbus,
  dbus-glib,
  fontconfig,
  freetype,
  gdk-pixbuf,
  glib,
  gtk3,
  libdrm,
  libgbm,
  libglvnd,
  libx11,
  libxcb,
  libxcomposite,
  libxcursor,
  libxdamage,
  libxext,
  libxfixes,
  libxi,
  libxrandr,
  libxrender,
  libxscrnsaver,
  libxtst,
  pango,
  patchelfUnstable,
  pciutils,
  trawlSrc,
  sources,
}:
let
  camoufoxVersion = sources.camoufox.version;
  camoufoxRelease = sources.camoufox.release;

  camoufoxArch = stdenv.hostPlatform.linuxArch;

  camoufoxHash =
    sources.camoufox.hashes.${stdenv.hostPlatform.system}
      or (throw "Unsupported system: ${stdenv.hostPlatform.system}");

  camoufoxZip = fetchurl {
    url = "https://github.com/daijro/camoufox/releases/download/v${camoufoxVersion}-${camoufoxRelease}/camoufox-${camoufoxVersion}-${camoufoxRelease}-lin.${camoufoxArch}.zip";
    hash = camoufoxHash;
  };

  uboXpi = fetchurl {
    url = "https://addons.mozilla.org/firefox/downloads/file/${sources.ublockOrigin.amoFileId}/ublock_origin-${sources.ublockOrigin.version}.xpi";
    inherit (sources.ublockOrigin) hash;
  };

  # Pinned immutable commit from wp-statistics/GeoLite2-City so Nix builds remain
  # reproducible even after rolling release mirrors prune older releases.
  geoLiteCityGz = fetchurl {
    url = "https://raw.githubusercontent.com/wp-statistics/GeoLite2-City/${sources.geoLiteCity.rev}/GeoLite2-City.mmdb.gz";
    inherit (sources.geoLiteCity) hash;
  };
in
stdenv.mkDerivation {
  pname = "trawl-camoufox";
  version = "${camoufoxVersion}-${camoufoxRelease}";

  dontUnpack = true;

  nativeBuildInputs = [
    autoPatchelfHook
    gzip
    patchelfUnstable
    python3
    unzip
  ];

  # Firefox/Camoufox uses Mozilla's "relrhack" to process relocations from a fixed
  # ELF offset; standard patchelf shifts sections and triggers SIGSEGV in libgkcodecs/libxul.
  patchelfFlags = [ "--no-clobber-old-sections" ];

  buildInputs = [
    alsa-lib
    at-spi2-atk
    at-spi2-core
    atk
    cairo
    dbus
    dbus-glib
    fontconfig
    freetype
    gdk-pixbuf
    glib
    gtk3
    libdrm
    libgbm
    libglvnd
    libx11
    libxcb
    libxcomposite
    libxcursor
    libxdamage
    libxext
    libxfixes
    libxi
    libxrandr
    libxrender
    libxscrnsaver
    libxtst
    pango
    pciutils
    stdenv.cc.cc.lib
  ];

  runtimeDependencies = [
    libdrm
    libgbm
    libglvnd
    pciutils
  ];

  # libmozwayland / vaapi / ffmpeg-libav optional plugins may reference Wayland or FFmpeg libs not used in headless/Xvfb mode.
  autoPatchelfIgnoreMissingDeps = [
    "libwayland-client.so.0"
    "libwayland-egl.so.1"
    "libmozgtk.so"
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p "$out"
    unzip -q "${camoufoxZip}" -d "$out"
    printf '{"version":"%s","release":"%s"}\n' "${camoufoxVersion}" "${camoufoxRelease}" > "$out/version.json"
    chmod -R u+rwX,go+rX "$out"

    # Match upstream TRAWL Linux-only profile: omit macOS and Windows spoofed fonts.
    rm -rf "$out/fonts/macos" "$out/fonts/windows"

    # Backport bundled certificate revocations (eMudhra OneCRL) offline.
    python3 "${trawlSrc}/packages/browser/security/backport-onecrl.py" "$out"

    # Unpack baked GeoLite2-City database and uBlock Origin addon for read-only rootfs.
    gzip -dc "${geoLiteCityGz}" > "$out/GeoLite2-City.mmdb"

    mkdir -p "$out/addons/UBO"
    unzip -q "${uboXpi}" -d "$out/addons/UBO"
    test -f "$out/addons/UBO/manifest.json"
    python3 -c 'import json, sys; assert json.load(open(sys.argv[1]))["version"] == sys.argv[2]' \
      "$out/addons/UBO/manifest.json" "${sources.ublockOrigin.version}"

    runHook postInstall
  '';

  meta = {
    description = "Pinned Camoufox browser bundle with OneCRL backport, GeoLite2-City database, and uBlock Origin for TRAWL";
    homepage = "https://github.com/daijro/camoufox";
    license = lib.licenses.mpl20;
    platforms = lib.platforms.linux;
  };
}
