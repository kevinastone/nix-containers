{
  postgresql,
  removeReferencesTo,
  stdenvNoCC,
}:
stdenvNoCC.mkDerivation {
  pname = "psql";
  inherit (postgresql) version;

  dontUnpack = true;
  dontBuild = true;

  nativeBuildInputs = [ removeReferencesTo ];

  installPhase = ''
    runHook preInstall

    install -Dm755 "${postgresql}/bin/psql" "$out/bin/psql"
    remove-references-to -t "${postgresql}" "$out/bin/psql"

    runHook postInstall
  '';

  # Guarantee the full postgresql server output never leaks into the runtime closure.
  disallowedReferences = [ postgresql ];

  meta = {
    description = "PostgreSQL interactive terminal client";
    inherit (postgresql.meta) homepage license platforms;
    mainProgram = "psql";
  };
}
