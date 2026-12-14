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
    semverTags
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

      checks.semver-tags =
        let
          failures = lib.runTests {
            testTwoPart = {
              expr = semverTags "8.0";
              expected = [
                "8.0"
                "8"
              ];
            };
            testTwoPartLeadingV = {
              expr = semverTags "v8.0";
              expected = [
                "v8.0"
                "8.0"
                "8"
              ];
            };
            testTwoPartZeroMajor = {
              expr = semverTags "0.9";
              expected = [ "0.9" ];
            };
            testThreePart = {
              expr = semverTags "1.2.3";
              expected = [
                "1.2.3"
                "1.2"
                "1"
              ];
            };
            testThreePartLeadingV = {
              expr = semverTags "v1.2.3";
              expected = [
                "v1.2.3"
                "1.2.3"
                "1.2"
                "1"
              ];
            };
            testThreePartZeroMajor = {
              expr = semverTags "0.17.0";
              expected = [
                "0.17.0"
                "0.17"
              ];
            };
            testFourPart = {
              expr = semverTags "5.16.3.9541";
              expected = [
                "5.16.3.9541"
                "5.16.3"
                "5.16"
                "5"
              ];
            };
            testFourPartZeroMajor = {
              expr = semverTags "0.1.2.3";
              expected = [
                "0.1.2.3"
                "0.1.2"
                "0.1"
              ];
            };
            testUnstable = {
              expr = semverTags "0-unstable-2026-12-11";
              expected = [ "0-unstable-2026-12-11" ];
            };
            testPrerelease = {
              expr = semverTags "1.2.3-rc1";
              expected = [ "1.2.3-rc1" ];
            };
          };
        in
        assert lib.assertMsg (failures == [ ]) "semverTags: ${builtins.toJSON failures}";
        pkgs.runCommand "check-semver-tags" { } ''
          touch "$out"
        '';
    };
}
