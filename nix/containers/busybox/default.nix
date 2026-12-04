{
  containerTools,
  pkgsStatic,
}:
containerTools.buildLayeredImage {
  name = "busybox";
  package = pkgsStatic.busybox;
  category = "utilities";
  config = {
    Entrypoint = [ ];
    Cmd = [ "/bin/sh" ];
    Env = [ "PATH=/bin" ];
  };
  structureTest = ./structure-test.yaml;
}
