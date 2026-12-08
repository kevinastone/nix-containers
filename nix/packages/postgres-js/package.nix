{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "postgres-js";
  version = "4.2.0";

  src = fetchFromGitHub {
    owner = "porsager";
    repo = "postgres";
    tag = "v${finalAttrs.version}";
    hash = "sha256-ABDuLDzAeuGjuc05Zqp7juihDIOy9mZLfweVESgkA3A=";
  };

  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/lib/node_modules/postgres/src"
    cp package.json "$out/lib/node_modules/postgres/"
    cp src/*.js "$out/lib/node_modules/postgres/src/"

    runHook postInstall
  '';

  meta = {
    description = "Fastest full featured PostgreSQL client for Node.js";
    homepage = "https://github.com/porsager/postgres";
    license = lib.licenses.unlicense;
  };
})
