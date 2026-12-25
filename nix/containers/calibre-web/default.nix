{
  calibre-web,
  containerTools,
}:
containerTools.buildLayeredImage {
  imports = [
    containerTools.mixins.configHome
    containerTools.mixins.python
  ];
  package = calibre-web;
  category = "media";
  # Disabled due to a broken upstream Python dependency in nixpkgs:
  # https://github.com/kevinastone/nix-containers/actions/runs/51855060632/job/160317094053
  meta.broken = true;
  dirs = {
    "/books" = { };
  };
  config = {
    Cmd = [
      "-p"
      "/config/app.db"
      "-g"
      "/config/gdrive.db"
    ];
    Volumes = {
      "/books" = { };
    };
    Env = [
      "CALIBRE_DBPATH=/config"
      "CACHE_DIRECTORY=/tmp"
    ];
    ExposedPorts = {
      "8083/tcp" = { };
    };
  };
  structureTest = ./structure-test.yaml;
}
