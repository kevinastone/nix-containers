{
  lib,
  buildGoModule,
  fetchFromGitHub,
  fetchPnpmDeps,
  libwebp,
  nix-update-script,
  nodejs_24,
  pkg-config,
  pnpmConfigHook,
  pnpm_10,
  stdenv,
  vips,
}:
let
  pname = "silo";
  version = "0.24.1";

  src = fetchFromGitHub {
    owner = "Silo-Server";
    repo = "silo-server";
    tag = "v${version}";
    hash = "sha256-qc76EAkHaHjZs7lVZhmvkZT5UfcsnIAInJVi2qs49Nc=";
  };

  frontend = stdenv.mkDerivation (finalAttrs: {
    pname = "${pname}-web";
    inherit version src;

    pnpmRoot = "web";

    pnpmDeps = fetchPnpmDeps {
      inherit (finalAttrs) pname version src;
      pnpm = pnpm_10;
      sourceRoot = "${finalAttrs.src.name}/web";
      fetcherVersion = 3;
      hash = "sha256-GoyS0zDbJZzLij9225fl4rugRfDdxBF6zBw9NdHj8xg=";
    };

    nativeBuildInputs = [
      nodejs_24
      pnpmConfigHook
      pnpm_10
    ];

    buildPhase = ''
      runHook preBuild
      pnpm --dir web exec vite build
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -r web/dist/. "$out/"
      runHook postInstall
    '';
  });
in
buildGoModule {
  inherit pname version src;

  vendorHash = "sha256-rq7hKP5UrOr2yXgGKUjLxz/ASarJW7cn0WcymFVjkN0=";

  subPackages = [ "cmd/silo" ];

  env.CGO_ENABLED = 1;

  nativeBuildInputs = [ pkg-config ];
  buildInputs = [
    libwebp
    vips
  ];

  preBuild = ''
    rm -rf web/dist
    mkdir -p web/dist
    cp -r ${frontend}/. web/dist/
  '';

  overrideModAttrs = _: {
    preBuild = "";
  };

  ldflags = [
    "-s"
    "-w"
    "-X github.com/Silo-Server/silo-server/internal/buildinfo.revisionOverride=v${version}"
    "-X github.com/Silo-Server/silo-server/internal/buildinfo.dirtyOverride=false"
    "-X github.com/Silo-Server/silo-server/internal/buildinfo.buildNumberOverride=${version}"
  ];

  # Tests require live PostgreSQL, Redis, and media fixtures.
  doCheck = false;

  passthru = {
    inherit frontend;
    updateScript = nix-update-script {
      extraArgs = [ "--use-github-releases" ];
    };
  };

  meta = {
    description = "Self-hosted media streaming server with a Go backend, React web UI, transcoding, and Jellyfin-compatible APIs";
    homepage = "https://github.com/Silo-Server/silo-server";
    license = lib.licenses.agpl3Plus;
    mainProgram = "silo";
    platforms = lib.platforms.linux;
  };
}
