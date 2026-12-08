{
  containerTools,
  peek-delivery-tracker,
  postgresql,
  writeNuApplication,
}:
let
  peek-migrate = writeNuApplication {
    name = "peek-migrate";
    file = ./migrate.nu;
    runtimeInputs = [ postgresql ];
  };
in
containerTools.buildLayeredImage {
  imports = [ containerTools.mixins.tmpHome ];

  package = peek-delivery-tracker;
  category = "productivity";
  description = "Self-hosted parcel and delivery tracker with runtime auth config and migration runner";
  contents = [
    peek-migrate
    postgresql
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
