{
  containerTools,
  qbittorrent-nox,
}:
containerTools.buildLayeredImage {
  imports = [ containerTools.mixins.configHome ];
  name = "qbittorrent";
  package = qbittorrent-nox;
  category = "media";
  config = {
    Env = [
      "QBT_CONFIRM_LEGAL_NOTICE=1"
    ];
    ExposedPorts = {
      "8080/tcp" = { };
      "6881/tcp" = { };
      "6881/udp" = { };
    };
  };
  structureTest = ./structure-test.yaml;
}
