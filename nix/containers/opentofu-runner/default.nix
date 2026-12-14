{
  containerTools,
  gitMinimal,
  gnupg,
  openssh,
  opentofu,
  tf-runner,
}:
containerTools.buildLayeredImage {
  imports = [
    containerTools.mixins.catatonit
    containerTools.mixins.shell
    containerTools.mixins.tmpHome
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
