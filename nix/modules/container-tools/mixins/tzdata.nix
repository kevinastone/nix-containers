{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.includeTzdata = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Include tzdata and set TZDIR (unless overridden in config.Env).";
  };

  config = lib.mkIf config.includeTzdata {
    contents = [ pkgs.tzdata ];
    config.Env = lib.mkBefore [ "TZDIR=${pkgs.tzdata}/share/zoneinfo" ];
  };
}
