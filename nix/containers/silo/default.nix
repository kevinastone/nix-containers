{
  containerTools,
  ffmpeg-headless,
  silo,
}:
containerTools.buildLayeredImage {
  imports = [ containerTools.mixins.tmpHome ];

  package = silo;
  category = "media";
  description = "Minimal self-hosted media streaming server with FFmpeg (Go backend, React web UI, libvips)";

  dirs = {
    "/tmp/silo-transcode" = { };
    "/var/lib/silo" = { };
    "/var/lib/silo/artwork" = { };
    "/var/lib/silo/plugins" = {
      mode = "0700";
    };
  };

  contents = [
    ffmpeg-headless
  ];

  config = {
    Env = [
      "PATH=/bin"
      "SILO_PLUGIN_CACHE_DIR=/var/lib/silo/plugins"
    ];
    ExposedPorts = {
      "8080/tcp" = { };
      "8094/udp" = { };
      "8096/tcp" = { };
      "13378/tcp" = { };
    };
    Volumes = {
      "/var/lib/silo" = { };
    };
  };

  structureTest = ./structure-test.yaml;

  variants = {
    full = ./full;
    full-plugins = ./full-plugins;
    plugins = ./plugins;
  };
}
