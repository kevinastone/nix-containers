{
  containerTools,
  jackett,
}:
containerTools.buildLayeredImage {
  imports = [
    containerTools.mixins.configHome
    containerTools.mixins.dotnet
  ];
  package = jackett;
  category = "media";
  config = {
    Cmd = [
      "--NoUpdates"
      "--DataFolder"
      "/config"
    ];
    ExposedPorts = {
      "9117/tcp" = { };
    };
  };
  structureTest = ./structure-test.yaml;
}
