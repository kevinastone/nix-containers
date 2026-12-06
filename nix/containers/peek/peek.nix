{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  makeBinaryWrapper,
  nodejs_26,
  nodejs-slim_26,
}:
buildNpmPackage (finalAttrs: {
  pname = "peek";
  version = "0-unstable-2026-12-06";

  src = fetchFromGitHub {
    owner = "plhery";
    repo = "peek-delivery-tracker";
    rev = "2c00c27a851e324840d3d291486b98bd92e25bfa";
    hash = "sha256-f3hZrhHBkhWhSh2O1sVOBENSz0gXR+HYMA2KozJbhKM=";
  };

  patches = [ ./runtime-auth-config.patch ];

  nodejs = nodejs_26;
  npmDepsHash = "sha256-TgVn+VMqyDB1Azr7MY11iratubbPKK/Z3l7wXyMAciY=";
  makeCacheWritable = true;

  nativeBuildInputs = [ makeBinaryWrapper ];

  env = {
    NEXT_TELEMETRY_DISABLED = "1";
    NEXT_PUBLIC_USE_API = "true";
    IMAGE_COMMIT = finalAttrs.src.rev;
  };

  # Prevent fixupPhase from rewriting .bin shebangs to full nodejs_26 (with npm).
  dontPatchShebangs = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/share/peek/supabase" "$out/bin"
    cp -r .next/standalone/. "$out/share/peek/"
    cp -r supabase/migrations "$out/share/peek/supabase/migrations"
    rm -rf "$out/share/peek/node_modules/.bin" "$out/share/peek/.next/cache"
    ln -s /tmp/.next-cache "$out/share/peek/.next/cache"

    makeBinaryWrapper "${lib.getExe nodejs-slim_26}" "$out/bin/peek" \
      --chdir "$out/share/peek" \
      --add-flags "--enable-source-maps" \
      --add-flags "$out/share/peek/server.js" \
      --set-default NODE_ENV production \
      --set-default NEXT_TELEMETRY_DISABLED 1 \
      --set-default HOSTNAME 0.0.0.0 \
      --set-default PORT 3000 \
      --set-default IMAGE_COMMIT "${finalAttrs.src.rev}"

    runHook postInstall
  '';

  passthru.nixUpdateArgs = [ "--version=branch" ];

  meta = {
    description = "Self-hosted parcel and delivery tracker";
    homepage = "https://github.com/plhery/peek-delivery-tracker";
    license = lib.licenses.agpl3Only;
    mainProgram = "peek";
    platforms = lib.platforms.linux;
  };
})
