{ config, lib, ... }:
let
  defaults = {
    HOME = "/tmp";
    XDG_CACHE_HOME = "/tmp/.cache";
    XDG_CONFIG_HOME = "/tmp/.config";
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
  config = {
    config.Env = lib.mkBefore (lib.mapAttrsToList (k: v: "${k}=${v}") defaults);
    structureTest = [
      {
        _name = "tmp-home";
        metadataTest.envVars = lib.mapAttrsToList (key: _: {
          inherit key;
          value = effectiveValue key;
        }) defaults;
      }
    ];
  };
}
