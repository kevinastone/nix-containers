{ lib, ... }:
{
  perSystem =
    {
      config,
      pkgs,
      writeNuApplication,
      ...
    }:
    let
      oci = import ./oci.nix {
        inherit lib;
      };
      inherit (import ./schema.nix { inherit lib; }) mkImageModule;
      mixins = import ./mixins;
      rootfs = import ./rootfs.nix {
        inherit lib;
        inherit (pkgs) dockerTools;
      };
      tests = import ./tests {
        inherit lib pkgs writeNuApplication;
      };
      mkBuildLayeredImage =
        {
          defaultDocumentation ? null,
        }:
        let
          evalImageConfig = import ./eval.nix {
            inherit
              lib
              oci
              mkImageModule
              pkgs
              defaultDocumentation
              ;
            inherit (config) containerTools;
            defaultModules = [ mixins.tzdata ];
          };
        in
        import ./build-image.nix {
          inherit
            lib
            pkgs
            oci
            rootfs
            evalImageConfig
            ;
          inherit (tests) mkTestSuite;
        };
      buildLayeredImage = mkBuildLayeredImage { };

      unitTestEval = import ./eval.nix {
        inherit
          lib
          oci
          mkImageModule
          pkgs
          ;
        inherit (config) containerTools;
        defaultModules = [ mixins.tzdata ];
      };
    in
    {
      options.containerTools = lib.mkOption {
        type = lib.types.attrsOf lib.types.raw;
        default = { };
      };

      config = {
        containerTools = tests // {
          inherit buildLayeredImage mixins mkBuildLayeredImage;
        };
        _module.args.containerTools = config.containerTools;

        checks.container-tools = import ./unit-tests.nix {
          inherit
            lib
            pkgs
            oci
            rootfs
            ;
          evalImageConfig = unitTestEval;
        };
      };
    };
}
