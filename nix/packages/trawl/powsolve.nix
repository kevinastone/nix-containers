{
  lib,
  rustPlatform,
  trawlSrc,
  sources,
}:
rustPlatform.buildRustPackage {
  pname = "trawl-powsolve";
  inherit (sources) version;
  src = trawlSrc;
  sourceRoot = "${trawlSrc.name}/native/powsolve";

  cargoLock.lockFile = "${trawlSrc}/native/powsolve/Cargo.lock";

  installPhase = ''
    runHook preInstall

    mkdir -p "$out"
    install -m 0755 target/*/release/libpowsolve.so "$out/libpowsolve.so"
    install -m 0644 ANUBIS-LICENSE "$out/ANUBIS-LICENSE"

    runHook postInstall
  '';

  meta = {
    description = "Native Rust proof-of-work solver library for TRAWL";
    homepage = "https://github.com/germondai/trawl";
    license = lib.licenses.agpl3Only;
    platforms = lib.platforms.linux;
  };
}
