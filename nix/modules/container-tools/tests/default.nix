{
  lib,
  pkgs,
  writeNuApplication,
}:
let
  wrapFlags =
    name: basePkg: flags:
    if flags == [ ] then
      basePkg
    else
      pkgs.runCommand name
        {
          nativeBuildInputs = [ pkgs.makeWrapper ];
          meta.mainProgram = name;
        }
        ''
          mkdir -p "$out/bin"
          makeWrapper ${lib.getExe basePkg} "$out/bin/${name}" ${lib.escapeShellArgs flags}
        '';

  testRunner = writeNuApplication {
    name = "run-container-tests";
    file = ./run-tests.nu;
  };

  ociTest = writeNuApplication {
    name = "oci-test";
    file = ./test-oci.nu;
  };

  structureTestBase = writeNuApplication {
    name = "structure-test";
    file = ./test-structure.nu;
    runtimeInputs = [ pkgs.container-structure-test ];
  };

  restrictedTestBase = writeNuApplication {
    name = "restricted-test";
    file = ./test-restricted.nu;
    runtimeInputs = [ pkgs.coreutils ];
  };

  smokeTestBase = writeNuApplication {
    name = "smoke-test";
    file = ./test-smoke.nu;
    runtimeInputs = [ pkgs.netcat-openbsd ];
  };

  yamlFormat = pkgs.formats.yaml { };

  renderConfig =
    prefix: idx: cfg:
    if builtins.isAttrs cfg && !(lib.isDerivation cfg) then
      let
        fileName =
          if cfg ? _name then "${cfg._name}-structure-test.yaml" else "${prefix}-${toString idx}.yaml";
        spec = {
          schemaVersion = "2.0.0";
        }
        // removeAttrs cfg [ "_name" ];
      in
      "${yamlFormat.generate fileName spec}"
    else
      "${cfg}";

  normalizeConfigs =
    prefix: configs:
    if configs == null then [ ] else lib.unique (lib.imap1 (renderConfig prefix) (lib.toList configs));

  configFlags = lib.concatMap (c: [
    "--append-flags"
    c
  ]);

  structureTest =
    configs:
    wrapFlags "structure-test" structureTestBase (
      configFlags (normalizeConfigs "structure-test" configs)
    );

  restrictedTest =
    {
      configs,
      readOnlyRoot ? true,
    }:
    wrapFlags "restricted-test" restrictedTestBase (
      lib.optionals (!readOnlyRoot) [
        "--add-flags"
        "--writable-root"
      ]
      ++ configFlags (normalizeConfigs "structure-test" configs)
    );

  smokeTest =
    {
      name,
      spec,
      readOnlyRoot ? true,
      runAsNonRoot ? true,
      volumes ? [ ],
    }:
    let
      cleanSpec =
        (removeAttrs spec [ "_module" ])
        // lib.optionalAttrs (spec.http != null) {
          http = removeAttrs spec.http [ "_module" ];
        };
      specFile = pkgs.writeText "${name}-smoke-test.json" (
        builtins.toJSON (
          cleanSpec
          // {
            inherit readOnlyRoot runAsNonRoot volumes;
          }
        )
      );
    in
    wrapFlags "smoke-test" smokeTestBase [
      "--add-flags"
      "--spec"
      "--add-flags"
      "${specFile}"
    ];

  builtinOrder = [
    "oci"
    "structure"
    "restricted"
    "smoke"
  ];

  mkTestSuite =
    {
      name,
      runAsNonRoot ? true,
      readOnlyRoot ? true,
      structureTestConfig ? [ ],
      smokeTest ? null,
      volumes ? [ ],
      extraTests ? { },
    }:
    let
      normalizedConfigs = normalizeConfigs "${name}-structure-test" structureTestConfig;

      defaultTests = {
        oci = ociTest;
      }
      // lib.optionalAttrs (normalizedConfigs != [ ]) {
        structure = structureTest normalizedConfigs;
      }
      // lib.optionalAttrs runAsNonRoot {
        restricted = restrictedTest {
          configs = normalizedConfigs;
          inherit readOnlyRoot;
        };
      }
      // lib.optionalAttrs (smokeTest != null) {
        smoke = smokeTestRunner {
          inherit
            name
            readOnlyRoot
            runAsNonRoot
            volumes
            ;
          spec = smokeTest;
        };
      };

      tests = lib.filterAttrs (_: v: v != null) (defaultTests // extraTests);

      orderedTestNames =
        (builtins.filter (k: tests ? ${k}) builtinOrder)
        ++ (builtins.filter (k: !(builtins.elem k builtinOrder)) (builtins.attrNames tests));

      testsFile = pkgs.writeText "${name}-tests.json" (
        builtins.toJSON (
          map (testName: {
            name = testName;
            bin = lib.getExe tests.${testName};
          }) orderedTestNames
        )
      );

      test = wrapFlags "${name}-tests" testRunner [
        "--add-flags"
        "--tests-json"
        "--add-flags"
        "${testsFile}"
      ];
    in
    {
      inherit tests test;
    };

  smokeTestRunner = smokeTest;
in
{
  inherit
    mkTestSuite
    ociTest
    restrictedTest
    smokeTest
    structureTest
    ;
}
