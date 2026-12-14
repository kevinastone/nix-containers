{
  config,
  lib,
  withSystem,
  ...
}:
let
  containersDir = ../../containers;

  containerDirs = builtins.attrNames (
    lib.filterAttrs (
      name: type: type == "directory" && builtins.pathExists (containersDir + "/${name}/default.nix")
    ) (builtins.readDir containersDir)
  );

  systemContainers = system: config.flake.legacyPackages.${system}.containers or { };

  ciMeta = import ./ci.nix {
    inherit lib withSystem systemContainers;
  };

  inherit (ciMeta)
    activeContainers
    ci
    containerArches
    containerNames
    firstDrv
    ;

  catalog = import ./catalog.nix {
    inherit
      activeContainers
      containerArches
      firstDrv
      ;
  };
in
{
  flake.lib = {
    containers = containerNames;
    inherit catalog ci;
  };

  perSystem =
    {
      pkgs,
      containerTools,
      ...
    }:
    let
      inherit (pkgs.stdenv.hostPlatform) isLinux;
      linuxSystem = "${pkgs.stdenv.hostPlatform.parsed.cpu.name}-linux";

      availableContainers =
        if isLinux then
          (import ./discovery.nix {
            inherit
              lib
              pkgs
              containersDir
              containerDirs
              containerTools
              ;
          }).availableContainers
        else
          { };
    in
    {
      packages = availableContainers;

      legacyPackages = {
        containers = if isLinux then availableContainers else systemContainers linuxSystem;

        containerTests =
          if isLinux then
            lib.mapAttrs (_: drv: drv.test) availableContainers
          else
            lib.listToAttrs (
              map (
                name:
                let
                  arches = containerArches name;
                  targetSystem =
                    if (systemContainers linuxSystem) ? ${name} then linuxSystem else (builtins.head arches).system;
                  drv = (systemContainers targetSystem).${name};
                in
                {
                  inherit name;
                  value = (containerTools.mkTestSuite drv.testSuiteArgs).test;
                }
              ) activeContainers
            );
      };
    };
}
