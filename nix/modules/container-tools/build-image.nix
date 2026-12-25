{
  lib,
  pkgs,
  oci,
  rootfs,
  evalImageConfig,
  mkTestSuite,
}:
let
  inherit (pkgs)
    dockerTools
    ;

  mkMeta =
    {
      package ? null,
      contents ? [ ],
      description ? null,
    }:
    let
      allPkgs = lib.optional (package != null) package ++ contents;
      pkgsWithPlatforms = builtins.filter (p: p.meta ? platforms) allPkgs;
      platforms = lib.foldl' (
        acc: p: lib.intersectLists acc p.meta.platforms
      ) lib.platforms.unix pkgsWithPlatforms;
      badPlatforms = lib.unique (lib.concatMap (p: p.meta.badPlatforms or [ ]) allPkgs);
    in
    {
      inherit platforms;
    }
    // lib.optionalAttrs (badPlatforms != [ ]) {
      inherit badPlatforms;
    }
    // lib.optionalAttrs (description != null) {
      inherit description;
    };

  mkSingleImage =
    {
      cfg,
      passthroughArgs,
      variants ? { },
    }:
    let
      inherit (cfg)
        package
        name
        tag
        category
        description
        documentation
        source
        licenses
        extraTags
        features
        runAsNonRoot
        readOnlyRoot
        user
        extraUsers
        includeCaCerts
        dirs
        structureTest
        smokeTest
        healthcheck
        contents
        config
        meta
        passthru
        extraCommands
        fakeRootCommands
        ;

      fs = rootfs.mkRootfs {
        inherit
          runAsNonRoot
          user
          extraUsers
          dirs
          extraCommands
          fakeRootCommands
          ;
      };

      baseContents =
        fs.nss
        ++ lib.optional includeCaCerts dockerTools.caCertificates
        ++ lib.optional (package != null) package;

      mergedContents = baseContents ++ contents;

      mergedConfig = oci.mkConfig {
        inherit
          name
          tag
          package
          description
          documentation
          source
          licenses
          runAsNonRoot
          user
          healthcheck
          config
          ;
      };

      builderArgs =
        passthroughArgs
        // {
          inherit name tag;
          config = mergedConfig;
          inherit (fs) extraCommands fakeRootCommands;
        }
        // lib.optionalAttrs (mergedContents != [ ]) {
          contents = lib.unique mergedContents;
        };

      closure = pkgs.closureInfo {
        rootPaths = mergedContents ++ [
          (pkgs.writeText "${name}-config.json" (
            builtins.toJSON {
              config = mergedConfig;
              inherit (fs) extraCommands fakeRootCommands;
            }
          ))
        ];
      };

      stream = dockerTools.streamLayeredImage (removeAttrs builderArgs [ "compressor" ]);

      imageUser = mergedConfig.User or "root";

      rootfsTest = rootfs.mkRootfsTest {
        inherit runAsNonRoot imageUser;
        inherit (fs) resolvedDirs;
      };

      testSuiteArgs = {
        inherit
          name
          readOnlyRoot
          runAsNonRoot
          smokeTest
          ;
        structureTestConfig = [ rootfsTest ] ++ structureTest;
        volumes = builtins.attrNames (mergedConfig.Volumes or { });
      };

      testSuite = mkTestSuite (
        testSuiteArgs
        // {
          extraTests = passthru.tests;
        }
      );

      autoMeta = mkMeta {
        inherit package description;
        contents = mergedContents;
      };

      cleanMeta = removeAttrs meta [
        "_module"
        "broken"
        "platforms"
      ];

      finalMeta =
        autoMeta
        // cleanMeta
        // lib.optionalAttrs meta.broken {
          broken = true;
        }
        // lib.optionalAttrs (meta.platforms != null) {
          platforms = lib.intersectLists autoMeta.platforms meta.platforms;
        };

      cleanPassthru = removeAttrs passthru [
        "_module"
        "tests"
      ];
    in
    (dockerTools.buildLayeredImage builderArgs).overrideAttrs (old: {
      meta = (old.meta or { }) // finalMeta;
      passthru =
        (old.passthru or { })
        // cleanPassthru
        // {
          inherit
            category
            closure
            extraTags
            features
            readOnlyRoot
            runAsNonRoot
            stream
            testSuiteArgs
            variants
            ;
          inherit imageUser;
          imageName = name;
          imageTag = tag;
        }
        // lib.optionalAttrs (package != null) {
          inherit package;
        }
        // testSuite;
    });
in
args:
let
  evaluated = evalImageConfig args;
  builtVariants = lib.mapAttrs (
    _: vEval:
    mkSingleImage {
      inherit (vEval) cfg passthroughArgs;
    }
  ) evaluated.variants;
in
mkSingleImage {
  inherit (evaluated) cfg passthroughArgs;
  variants = builtVariants;
}
