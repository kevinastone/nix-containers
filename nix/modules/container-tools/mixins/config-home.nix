{ config, lib, ... }:
let
  defaults = {
    HOME = "/config";
    XDG_CACHE_HOME = "/tmp/.cache";
    XDG_CONFIG_HOME = "/config";
    XDG_DATA_HOME = "/config";
  };

  effectiveValue =
    key:
    let
      prefix = "${key}=";
      matches = builtins.filter (lib.hasPrefix prefix) config.config.Env;
    in
    lib.removePrefix prefix (lib.last matches);
in
{
  imports = [ ./config-dir.nix ];

  config = {
    config.Env = lib.mkBefore (lib.mapAttrsToList (k: v: "${k}=${v}") defaults);
    structureTest = [
      {
        _name = "config-home";
        metadataTest.envVars = lib.mapAttrsToList (key: _: {
          inherit key;
          value = effectiveValue key;
        }) defaults;
      }
    ];
  };
}
