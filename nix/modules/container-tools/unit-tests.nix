{
  lib,
  pkgs,
  oci,
  rootfs,
  evalImageConfig,
}:
let
  defaultUser = {
    name = "nonroot";
    uid = 65532;
    gid = 65532;
    home = "/home/nonroot";
  };

  baseOciArgs = {
    name = "demo";
    tag = "1.0.0";
    package = null;
    description = "Demo image";
    documentation = "https://example.com/demo";
    source = oci.defaultSource;
    licenses = "MIT";
    runAsNonRoot = true;
    user = defaultUser;
    config = {
      Entrypoint = null;
      Cmd = null;
      User = null;
      WorkingDir = null;
      StopSignal = null;
      Env = [ ];
      ExposedPorts = { };
      Volumes = { };
      Labels = { };
    };
  };

  evaluatedWithVariant = evalImageConfig {
    name = "app";
    tag = "1.2.3";
    category = "utilities";
    description = "Base app";
    extraTags = [ "stable" ];
    features = [ "base" ];
    dirs."/data" = { };
    config.Env = [
      "A=1"
      "B=2"
    ];
    variants.custom = {
      description = "Custom variant";
      extraTags = [ "custom" ];
      features = [ "extra" ];
      dirs."/cache" = {
        mode = "0750";
      };
      config.Env = [
        "B=override"
        "C=3"
      ];
    };
  };

  failures = lib.runTests {
    testFormatLicensesString = {
      expr = oci.formatLicenses "MIT";
      expected = "MIT";
    };

    testFormatLicensesAttrset = {
      expr = oci.formatLicenses lib.licenses.asl20;
      expected = "Apache-2.0";
    };

    testFormatLicensesListDedup = {
      expr = oci.formatLicenses [
        lib.licenses.mit
        lib.licenses.asl20
        lib.licenses.mit
      ];
      expected = "MIT AND Apache-2.0";
    };

    testFormatLicensesEmpty = {
      expr = oci.formatLicenses [ ];
      expected = null;
    };

    testMkConfigDedupEnvAndHome = {
      expr =
        (oci.mkConfig (
          baseOciArgs
          // {
            config = baseOciArgs.config // {
              Env = [
                "FOO=1"
                "BAR=2"
                "FOO=3"
              ];
            };
          }
        )).Env;
      expected = [
        "HOME=/home/nonroot"
        "BAR=2"
        "FOO=3"
      ];
    };

    testMkConfigExplicitHomeSuppressesDefault = {
      expr =
        (oci.mkConfig (
          baseOciArgs
          // {
            config = baseOciArgs.config // {
              Env = [ "HOME=/config" ];
            };
          }
        )).Env;
      expected = [ "HOME=/config" ];
    };

    testMkConfigDefaultNonRootUser = {
      expr = (oci.mkConfig baseOciArgs).User;
      expected = "65532:65532";
    };

    testMkConfigLabelMerge = {
      expr =
        (oci.mkConfig (
          baseOciArgs
          // {
            config = baseOciArgs.config // {
              Labels = {
                "org.opencontainers.image.title" = "override";
                "custom.label" = "yes";
              };
            };
          }
        )).Labels;
      expected = {
        "custom.label" = "yes";
        "org.opencontainers.image.description" = "Demo image";
        "org.opencontainers.image.documentation" = "https://example.com/demo";
        "org.opencontainers.image.licenses" = "MIT";
        "org.opencontainers.image.source" = oci.defaultSource;
        "org.opencontainers.image.title" = "override";
        "org.opencontainers.image.version" = "1.0.0";
      };
    };

    testVariantAutoName = {
      expr = evaluatedWithVariant.variants.custom.cfg.name;
      expected = "app-custom";
    };

    testVariantInheritsAndOverridesScalars = {
      expr = {
        inherit (evaluatedWithVariant.variants.custom.cfg) tag category description;
      };
      expected = {
        tag = "1.2.3";
        category = "utilities";
        description = "Custom variant";
      };
    };

    testVariantMergesCollections = {
      expr = {
        extraTags = lib.sort builtins.lessThan evaluatedWithVariant.variants.custom.cfg.extraTags;
        features = lib.sort builtins.lessThan evaluatedWithVariant.variants.custom.cfg.features;
        dirNames = builtins.attrNames evaluatedWithVariant.variants.custom.cfg.dirs;
      };
      expected = {
        extraTags = [
          "custom"
          "stable"
        ];
        features = [
          "base"
          "extra"
        ];
        dirNames = [
          "/cache"
          "/data"
        ];
      };
    };

    testRejectDoubleDashName = {
      expr =
        (builtins.tryEval (evalImageConfig {
          name = "bad--name";
          tag = "1.0.0";
        })).success;
      expected = false;
    };

    testRejectUserWhenRoot = {
      expr =
        (builtins.tryEval (evalImageConfig {
          name = "rootapp";
          tag = "1.0.0";
          runAsNonRoot = false;
          user.uid = 1000;
        })).success;
      expected = false;
    };

    testRejectDuplicateUsernames = {
      expr =
        (builtins.tryEval (evalImageConfig {
          name = "dupuser";
          tag = "1.0.0";
          extraUsers.nonroot.uid = 1000;
        })).success;
      expected = false;
    };

    testRejectNestedVariants = {
      expr =
        (builtins.tryEval
          (evalImageConfig {
            name = "nested";
            tag = "1.0.0";
            variants.a = {
              variants.b = { };
            };
          }).variants.a
        ).success;
      expected = false;
    };

    testRootfsIncludesTmpAndHome = {
      expr =
        let
          fs = rootfs.mkRootfs {
            runAsNonRoot = true;
            user = defaultUser;
            extraUsers = { };
            dirs = { };
            extraCommands = "";
            fakeRootCommands = "";
          };
        in
        lib.hasInfix "./tmp" fs.fakeRootCommands && lib.hasInfix "./home/nonroot" fs.fakeRootCommands;
      expected = true;
    };

    testRootfsRejectsRootDir = {
      expr =
        (builtins.tryEval
          (rootfs.mkRootfs {
            runAsNonRoot = true;
            user = defaultUser;
            extraUsers = { };
            dirs."/" = {
              mode = "0755";
              uid = 0;
              gid = 0;
            };
            extraCommands = "";
            fakeRootCommands = "";
          }).extraCommands
        ).success;
      expected = false;
    };
  };
in
assert lib.assertMsg (failures == [ ]) "containerTools unit tests: ${builtins.toJSON failures}";
pkgs.runCommand "check-container-tools" { } ''
  touch "$out"
''
