{
  postgresql_18,
  removeReferencesTo,
  stdenvNoCC,
}:
stdenvNoCC.mkDerivation {
  pname = "pg-backup-tools";
  inherit (postgresql_18) version;

  dontUnpack = true;
  dontBuild = true;

  nativeBuildInputs = [ removeReferencesTo ];

  installPhase = ''
    runHook preInstall

    for bin in pg_dump pg_restore; do
      install -Dm755 "${postgresql_18}/bin/$bin" "$out/bin/$bin"
      remove-references-to -t "${postgresql_18}" "$out/bin/$bin"
    done

    runHook postInstall
  '';

  # Guarantee the full postgresql server output never leaks into the runtime closure.
  disallowedReferences = [ postgresql_18 ];

  meta = {
    description = "PostgreSQL 18 backup and restore client tools (pg_dump, pg_restore)";
    inherit (postgresql_18.meta) homepage license platforms;
    mainProgram = "pg_dump";
  };
}
