{
  callPackage,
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
  imports = [
    containerTools.mixins.catatonit
    containerTools.mixins.shell
  ];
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
  ];
  config = {
    Env = [
      "GNUPGHOME=/tmp"
    ];
    ExposedPorts = {
      "30000/tcp" = { };
    };
  };
  structureTest = ./structure-test.yaml;
}
