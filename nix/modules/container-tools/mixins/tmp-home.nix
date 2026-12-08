{ lib, ... }:
{
  config = {
    config.Env = lib.mkBefore [
      "HOME=/tmp"
      "XDG_CACHE_HOME=/tmp/.cache"
      "XDG_CONFIG_HOME=/tmp/.config"
    ];
    structureTest = [
      {
        _name = "tmp-home";
        metadataTest.envVars = [
          {
            key = "HOME";
            value = "/tmp";
          }
          {
            key = "XDG_CACHE_HOME";
            value = "/tmp/.cache";
          }
          {
            key = "XDG_CONFIG_HOME";
            value = "/tmp/.config";
          }
        ];
      }
    ];
  };
}
