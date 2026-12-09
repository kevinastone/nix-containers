{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  makeBinaryWrapper,
  nix-update-script,
  # Full nodejs_26 (including npm) is required by buildNpmPackage at build time;
  # nodejs-slim_26 is used at runtime so the final OCI image omits npm/build tooling.
  nodejs_26,
  nodejs-slim_26,
}:
buildNpmPackage (finalAttrs: {
  pname = "peek-delivery-tracker";
  # Upstream deploys the web app from `main` without semver tags (tags are mobile-only).
  # Maintained automatically via `update-packages.yaml` using `nix-update --version=branch`,
  # which bumps `version`, `rev`, `src.hash`, and `npmDepsHash`.
  version = "0-unstable-2026-12-07";

  src = fetchFromGitHub {
    owner = "plhery";
    repo = finalAttrs.pname;
    rev = "99a1de5019f21a4e8f13375abf42eb8797564202";
    hash = "sha256-R5ku4X1zreZRvcLavuhDI340wNJgHcG/lQ2qttZbdHk=";
  };

  patches = [ ./runtime-auth-config.patch ];

  nodejs = nodejs_26;
  npmDepsHash = "sha256-OcEMhhOjj6Yp9OE+P7FgRoh14fPFfQgrTuqaZcjAnfU=";
  # Next.js / npm ci writes cache metadata during the offline build; without a
  # writable npm cache copy, buildNpmPackage fails with EROFS/EACCES.
  makeCacheWritable = true;

  nativeBuildInputs = [ makeBinaryWrapper ];

  env = {
    NEXT_TELEMETRY_DISABLED = "1";
    NEXT_PUBLIC_USE_API = "true";
    IMAGE_COMMIT = finalAttrs.src.rev;
    # Next.js 16 type-checking + Turbopack build exceeds Node's default 2 GiB heap
    # limit on smaller hosts/VMs.
    NODE_OPTIONS = "--max-old-space-size=4096";
  };

  # Enforce that full nodejs_26 (with npm/npx) never leaks into the runtime closure
  # (e.g. via shebangs patched by npmConfigHook during configurePhase).
  disallowedReferences = [ nodejs_26 ];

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

    # Remove Next.js build-time output file tracing manifests (*.nft.json) and
    # unused TypeScript declarations; upstream's broad outputFileTracingIncludes
    # writes ~4-5 MiB per route (~680 MiB total) that server.js never reads at runtime.
    find "$out/share/peek/.next" -type f -name '*.nft.json' -delete
    find "$out/share/peek/node_modules" -type f \( -name '*.d.ts' -o -name '*.d.mts' -o -name '*.d.cts' \) -delete

    # npmConfigHook patches node_modules shebangs to full nodejs_26 before buildPhase;
    # repoint any surviving traced scripts (e.g. universal-parcel-scraper/dist/cli/index.js)
    # to nodejs-slim_26 so full nodejs_26 + npm stay out of the runtime closure.
    while IFS= read -r -d "" file; do
      chmod u+w "$file"
      sed -i "1s|^#!${nodejs_26}/bin/node|#!${lib.getExe nodejs-slim_26}|" "$file"
    done < <(grep -rlZ "^#!${nodejs_26}/bin/node" "$out/share/peek/node_modules" || true)

    ln -s /tmp/.next-cache "$out/share/peek/.next/cache"

    makeBinaryWrapper "${lib.getExe nodejs-slim_26}" "$out/bin/peek" \
      --chdir "$out/share/peek" \
      --add-flags "--enable-source-maps" \
      --add-flags "--import" \
      --add-flags "$out/share/peek/derive-supabase-keys.mjs" \
      --add-flags "--import" \
      --add-flags "$out/share/peek/precompressed-static.mjs" \
      --add-flags "$out/share/peek/server.js" \
      --set-default NODE_ENV production \
      --set-default NEXT_TELEMETRY_DISABLED 1 \
      --set-default HOSTNAME 0.0.0.0 \
      --set-default PORT 3000 \
      --set-default IMAGE_COMMIT "${finalAttrs.src.rev}"

    runHook postInstall
  '';

  # Ignore mobile-only `android-source-*` git tags when computing `0-unstable-YYYY-MM-DD`.
  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--version=branch"
      "--version-regex=^(0-unstable-.*)$"
    ];
  };

  meta = {
    description = "Self-hosted parcel and delivery tracker";
    homepage = "https://github.com/plhery/peek-delivery-tracker";
    license = lib.licenses.agpl3Only;
    mainProgram = "peek";
  };
})
