{
  lib,
  callPackage,
  containerTools,
  postgresql,
  writeNuApplication,
}:
let
  peek = callPackage ./peek.nix { };

  peek-migrate = writeNuApplication {
    name = "peek-migrate";
    file = ./migrate.nu;
    runtimeInputs = [ postgresql ];
  };
in
containerTools.buildLayeredImage {
  name = "peek";
  package = peek;
  category = "utilities";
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
      "HOME=/tmp"
      "XDG_CACHE_HOME=/tmp/.cache"
      "XDG_CONFIG_HOME=/tmp/.config"
    ];
    ExposedPorts = {
      "3000/tcp" = { };
    };
  };
  structureTest = ./structure-test.yaml;
  meta.platforms = lib.platforms.linux;

  variants.chrome-shell = ./chrome-shell;
}
