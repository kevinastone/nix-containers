{
  containerTools,
  prometheus-nut-exporter,
}:
containerTools.buildLayeredImage {
  imports = [ containerTools.mixins.go ];
  name = "prometheus-nut-exporter";
  package = prometheus-nut-exporter;
  category = "monitoring";
  config = {
    ExposedPorts = {
      "9199/tcp" = { };
    };
  };
  structureTest = ./structure-test.yaml;
}
