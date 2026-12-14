{ config, lib, ... }:
{
  config = {
    dirs."/config" = { };
    config = {
      WorkingDir = lib.mkDefault "/config";
      Volumes."/config" = { };
    };
    structureTest = [
      {
        _name = "config-dir";
        metadataTest = {
          volumes = [ "/config" ];
        }
        // lib.optionalAttrs (config.config.WorkingDir == "/config") {
          workdir = "/config";
        };
      }
    ];
  };
}
