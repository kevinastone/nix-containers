{
  lib,
  containerTools,
  makeBinaryWrapper,
  nodejs-slim_26,
  peek-delivery-tracker,
  psql,
  runCommand,
}:
let
  peek-migrate =
    runCommand "peek-migrate"
      {
        nativeBuildInputs = [ makeBinaryWrapper ];
        meta.mainProgram = "peek-migrate";
      }
      ''
        mkdir -p "$out/bin"
        makeBinaryWrapper "${lib.getExe nodejs-slim_26}" "$out/bin/peek-migrate" \
          --add-flags "${./migrate.mjs}" \
          --prefix PATH : "${lib.makeBinPath [ psql ]}"
      '';
in
containerTools.buildLayeredImage {
  imports = [ containerTools.mixins.tmpHome ];

  package = peek-delivery-tracker;
  category = "productivity";
  description = "Self-hosted parcel and delivery tracker with runtime auth config and migration runner";
  contents = [
    peek-migrate
    psql
  ];
  config = {
    Env = [
      "NODE_ENV=production"
      "NEXT_TELEMETRY_DISABLED=1"
      "HOSTNAME=0.0.0.0"
      "PORT=3000"
    ];
    ExposedPorts = {
      "3000/tcp" = { };
    };
  };
  structureTest = ./structure-test.yaml;

  variants.chrome-shell = ./chrome-shell;
}
