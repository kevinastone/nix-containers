{
  lib,
  containerTools,
  makeBinaryWrapper,
  nodejs-slim_26,
  peek-delivery-tracker,
  postgres-js,
  runCommand,
}:
let
  peek-migrate =
    runCommand "peek-migrate"
      {
        nativeBuildInputs = [ makeBinaryWrapper ];
      }
      ''
        mkdir -p "$out/share/peek-migrate" "$out/bin"
        install -m 0644 ${./migrate.mjs} "$out/share/peek-migrate/migrate.mjs"
        ln -s "${postgres-js}/lib/node_modules" "$out/share/peek-migrate/node_modules"

        makeBinaryWrapper "${lib.getExe nodejs-slim_26}" "$out/bin/peek-migrate" \
          --add-flags "$out/share/peek-migrate/migrate.mjs"
      '';
in
containerTools.buildLayeredImage {
  imports = [ containerTools.mixins.tmpHome ];

  package = peek-delivery-tracker;
  category = "productivity";
  description = "Self-hosted parcel and delivery tracker with runtime auth config and migration runner";
  contents = [
    peek-migrate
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
