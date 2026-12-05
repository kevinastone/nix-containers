{
  lib,
  stdenv,
  callPackage,
  catatonit,
  containerTools,
  gitMinimal,
  gnupg,
  openssh,
  opentofu,
}:
let
  tf-runner = callPackage ./tf-runner.nix { };
in
containerTools.buildLayeredImage {
  imports = [ containerTools.mixins.shell ];
  name = "opentofu-runner";
  package = tf-runner;
  extraTags = [ "${tf-runner.version}-tofu${opentofu.version}" ];
  category = "infrastructure";
  description = "Flux Tofu Controller runner with OpenTofu";
  user.name = "runner";
  contents = [
    gitMinimal
    gnupg
    openssh
    opentofu
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [ catatonit ];
  config = {
    Entrypoint = [
      "/bin/catatonit"
      "--"
      (lib.getExe tf-runner)
    ];
    Env = [
      "GNUPGHOME=/tmp"
    ];
    ExposedPorts = {
      "30000/tcp" = { };
    };
  };
  structureTest = ./structure-test.yaml;
  meta.platforms = lib.platforms.linux;
}
