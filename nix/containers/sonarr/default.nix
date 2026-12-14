{
  containerTools,
  sonarr,
}:
containerTools.buildLayeredImage {
  imports = [ containerTools.mixins.servarr ];
  package = sonarr;
  category = "media";
  config = {
    Cmd = [
      "--nobrowser"
      "--data=/config"
    ];
    ExposedPorts = {
      "8989/tcp" = { };
    };
  };
  structureTest = ./structure-test.yaml;
}
