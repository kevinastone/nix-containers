{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  makeBinaryWrapper,
  # Full nodejs_26 (including npm) is required by buildNpmPackage at build time;
  # nodejs-slim_26 is used at runtime so the final OCI image omits npm/build tooling.
  nodejs_26,
  nodejs-slim_26,
}:
buildNpmPackage (finalAttrs: {
  pname = "peek";
  # Upstream deploys the web app from `main` without semver tags (tags are mobile-only).
  # Maintained automatically via `update-packages.yaml` using `nix-update --version=branch`,
  # which bumps `version`, `rev`, `src.hash`, and `npmDepsHash`.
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
  # Next.js / npm ci writes cache metadata during the offline build; without a
  # writable npm cache copy, buildNpmPackage fails with EROFS/EACCES.
  makeCacheWritable = true;

  nativeBuildInputs = [ makeBinaryWrapper ];

  env = {
    NEXT_TELEMETRY_DISABLED = "1";
    NEXT_PUBLIC_USE_API = "true";
    IMAGE_COMMIT = finalAttrs.src.rev;
  };

  # Skip fixupPhase's patchShebangs so helper scripts inside traced node_modules
  # (e.g. playwright-core/cli.js) are not rewritten to full nodejs_26, which would
  # pull npm and build tooling into the runtime closure alongside nodejs-slim_26.
  dontPatchShebangs = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/share/peek/supabase" "$out/bin"
    cp -r .next/standalone/. "$out/share/peek/"
    cp -r supabase/migrations "$out/share/peek/supabase/migrations"
    install -m 0644 ${./derive-supabase-keys.mjs} "$out/share/peek/derive-supabase-keys.mjs"
    rm -rf "$out/share/peek/node_modules/.bin" "$out/share/peek/.next/cache"
    ln -s /tmp/.next-cache "$out/share/peek/.next/cache"

    makeBinaryWrapper "${lib.getExe nodejs-slim_26}" "$out/bin/peek" \
      --chdir "$out/share/peek" \
      --add-flags "--enable-source-maps" \
      --add-flags "--import" \
      --add-flags "$out/share/peek/derive-supabase-keys.mjs" \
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
