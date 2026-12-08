{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkOption types;
  cfg = config.catatonit;

  defaultEntrypoint = [
    "/bin/catatonit"
  ]
  ++ cfg.extraArgs
  ++ [
    "--"
  ]
  ++ cfg.command;

  entrypoint = config.config.Entrypoint;
  hasCatatonitEntrypoint =
    entrypoint != null && entrypoint != [ ] && builtins.head entrypoint == "/bin/catatonit";
in
{
  options.catatonit = {
    extraArgs = mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = "Extra flags passed to `catatonit` before `--` (e.g. `[ \"-P\" ]`).";
    };
    command = mkOption {
      type = types.listOf types.str;
      default = lib.optionals (config.package != null) [ (lib.getExe config.package) ];
      description = "Command argv appended after `/bin/catatonit --` in `config.Entrypoint`.";
    };
  };

  config = {
    meta.platforms = lib.mkOptionDefault lib.platforms.linux;
    contents = lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.catatonit ];
    config.Entrypoint = lib.mkDefault defaultEntrypoint;
    extraCommands =
      assert lib.assertMsg hasCatatonitEntrypoint
        "containerTools.mixins.catatonit: `config.Entrypoint` must start with `/bin/catatonit` (set `catatonit.command` / `catatonit.extraArgs` instead of overriding `config.Entrypoint`)";
      "";
    structureTest = [
      {
        _name = "${config.name}-catatonit";
        metadataTest.entrypoint = entrypoint;
        commandTests = [
          {
            name = "catatonit version";
            command = "catatonit";
            args = [ "--version" ];
            expectedOutput = [ "_catatonit" ];
          }
        ];
      }
    ];
  };
}
