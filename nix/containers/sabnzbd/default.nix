{
  containerTools,
  sabnzbd,
  unrar,
}:
containerTools.buildLayeredImage {
  imports = [
    containerTools.mixins.configHome
    containerTools.mixins.python
  ];
  package = sabnzbd;
  category = "media";
  licenses = [
    sabnzbd.meta.license
    unrar.meta.license
  ];
  contents = [ unrar ];
  config = {
    Cmd = [
      "--browser"
      "0"
      "--server"
      "[::]:8080"
      "--config-file"
      "/config/sabnzbd.ini"
      "--console"
    ];
    ExposedPorts = {
      "8080/tcp" = { };
    };
  };
  structureTest = ./structure-test.yaml;
}
