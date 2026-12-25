{ lib }:
let
  inherit (lib) mkOption types;

  containerNameType = types.strMatching "^[a-z0-9][a-z0-9._-]*$";

  categoryType = types.enum [
    "databases"
    "infrastructure"
    "media"
    "monitoring"
    "networking"
    "productivity"
    "security"
    "utilities"
  ];

  mkUserSubmodule =
    {
      defaultName ? null,
      defaultUid ? null,
    }:
    types.submodule (
      { name, config, ... }:
      {
        options = {
          name = mkOption {
            type = types.nonEmptyStr;
            default = if defaultName != null then defaultName else name;
            description = "Username recorded in /etc/passwd and /etc/group.";
          };
          uid = mkOption (
            {
              type = types.ints.positive;
              description = "Numeric UID (> 0).";
            }
            // lib.optionalAttrs (defaultUid != null) {
              default = defaultUid;
            }
          );
          gid = mkOption {
            type = types.ints.positive;
            default = config.uid;
            description = "Numeric GID (> 0).";
          };
          home = mkOption {
            type = types.nullOr (types.strMatching "^/.+");
            default = "/home/${config.name}";
            description = "Absolute home directory path (created automatically), or null to omit.";
          };
        };
      }
    );

  userSubmodule = mkUserSubmodule {
    defaultName = "nonroot";
    defaultUid = 65532;
  };

  extraUserSubmodule = mkUserSubmodule { };

  dirSubmodule =
    defaultUid: defaultGid:
    types.submodule {
      options = {
        mode = mkOption {
          type = types.strMatching "^[0-7]{3,4}$";
          default = "0755";
          description = "Octal file mode string (e.g. \"0755\" or \"1777\").";
        };
        uid = mkOption {
          type = types.ints.unsigned;
          default = defaultUid;
          description = "Numeric owner UID.";
        };
        gid = mkOption {
          type = types.ints.unsigned;
          default = defaultGid;
          description = "Numeric owner GID.";
        };
      };
    };

  ociConfigSubmodule = types.submodule {
    freeformType = types.attrsOf types.raw;
    options = {
      Entrypoint = mkOption {
        type = types.nullOr (types.listOf types.str);
        default = null;
        description = "Container entrypoint argv.";
      };
      Cmd = mkOption {
        type = types.nullOr (types.listOf types.str);
        default = null;
        description = "Default arguments passed to Entrypoint.";
      };
      User = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Container runtime User[:Group] override.";
      };
      WorkingDir = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Working directory for Entrypoint/Cmd.";
      };
      StopSignal = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Signal used to stop the container.";
      };
      Env = mkOption {
        type = types.listOf types.str;
        default = [ ];
        description = "Environment variables (KEY=VALUE).";
      };
      ExposedPorts = mkOption {
        type = types.attrsOf (types.attrsOf types.raw);
        default = { };
        description = "Exposed ports (e.g. { \"8080/tcp\" = { }; }).";
      };
      Volumes = mkOption {
        type = types.attrsOf (types.attrsOf types.raw);
        default = { };
        description = "Mount point volumes (e.g. { \"/config\" = { }; }).";
      };
      Labels = mkOption {
        type = types.attrsOf types.str;
        default = { };
        description = "Additional OCI image labels.";
      };
    };
  };

  platformsType = lib.mkOptionType {
    name = "platforms";
    description = "list of Nix platforms (intersected across definitions)";
    check = v: builtins.isList v && builtins.all builtins.isString v;
    merge =
      _loc: defs:
      let
        lists = map (d: d.value) defs;
      in
      lib.foldl' lib.intersectLists (builtins.head lists) (builtins.tail lists);
  };

  metaSubmodule = types.submodule {
    freeformType = types.attrsOf types.raw;
    options = {
      broken = mkOption {
        type = types.bool;
        default = false;
        description = "Mark the container image as broken to exclude it from discovery, packages, CI, and the catalog.";
      };
      platforms = mkOption {
        type = types.nullOr platformsType;
        default = null;
        description = "Supported Nix platforms (intersected across modules, variants, and package/contents).";
      };
    };
  };

  passthruSubmodule = types.submodule {
    freeformType = types.attrsOf types.raw;
    options = {
      tests = mkOption {
        type = types.attrsOf (types.nullOr types.package);
        default = { };
        description = "Additional or overridden container test derivations.";
      };
    };
  };

  licenseType = types.oneOf [
    types.str
    (types.attrsOf types.anything)
    (types.listOf licenseType)
  ];

  structureTestSpecType = types.addCheck (types.attrsOf types.anything) (v: !(lib.isDerivation v));

  structureTestItemType = types.oneOf [
    types.path
    types.str
    types.package
    structureTestSpecType
  ];

  mkImageModule =
    {
      defaultSource,
      defaultDocumentation ? null,
      formatLicenses,
      packageLicense,
    }:
    { config, ... }:
    let
      defaultUid = if config.runAsNonRoot then config.user.uid else 0;
      defaultGid = if config.runAsNonRoot then config.user.gid else 0;
    in
    {
      freeformType = types.attrsOf types.raw;

      options = {
        package = mkOption {
          type = types.nullOr types.package;
          default = null;
          description = "Primary package used to derive name, tag, description, licenses, Entrypoint, and contents.";
        };
        name = mkOption {
          type = containerNameType;
          default =
            if config.package != null then
              config.package.pname
            else
              throw "containerTools: `name` or `package` must be provided";
          description = "OCI image name.";
        };
        tag = mkOption {
          type = types.nonEmptyStr;
          default =
            if config.package != null then
              config.package.version
            else
              throw "containerTools: `tag` or `package` must be provided";
          description = "OCI image version tag.";
        };
        category = mkOption {
          type = categoryType;
          default = "utilities";
          description = "Catalog category used to group related containers in documentation.";
        };
        description = mkOption {
          type = types.nullOr types.str;
          default = if config.package != null then config.package.meta.description or null else null;
          description = "OCI org.opencontainers.image.description label.";
        };
        source = mkOption {
          type = types.nonEmptyStr;
          default = defaultSource;
          description = "OCI org.opencontainers.image.source label.";
        };
        documentation = mkOption {
          type = types.nullOr types.nonEmptyStr;
          default = if defaultDocumentation != null then defaultDocumentation config else null;
          description = "OCI org.opencontainers.image.documentation label.";
        };
        licenses = mkOption {
          type = types.nullOr licenseType;
          default = if config.package != null then packageLicense config.package else null;
          apply = v: if v == null then null else formatLicenses v;
          description = "SPDX license expression or nixpkgs meta.license value(s) for org.opencontainers.image.licenses.";
        };
        extraTags = mkOption {
          type = types.listOf (types.strMatching "^[A-Za-z0-9_][A-Za-z0-9._-]{0,127}$");
          default = [ ];
          description = "Additional OCI image tags published alongside version and semver tags.";
        };
        features = mkOption {
          type = types.listOf types.nonEmptyStr;
          default = [ ];
          description = "Notable container traits or capabilities surfaced in the catalog Features column.";
        };
        runAsNonRoot = mkOption {
          type = types.bool;
          default = true;
          description = "Run container as a numeric non-root user and enable restricted PSS tests.";
        };
        readOnlyRoot = mkOption {
          type = types.bool;
          default = true;
          description = "Support running with a read-only root filesystem and enforce --read-only in restricted PSS tests.";
        };
        user = mkOption {
          type = userSubmodule;
          default = { };
          description = "Primary non-root user identity when runAsNonRoot = true.";
        };
        extraUsers = mkOption {
          type = types.attrsOf extraUserSubmodule;
          default = { };
          description = "Additional /etc/passwd and /etc/group entries (e.g. privilege-dropping daemon users).";
        };
        includeCaCerts = mkOption {
          type = types.bool;
          default = true;
          description = "Include CA certificates in the image.";
        };
        dirs = mkOption {
          type = types.attrsOf (dirSubmodule defaultUid defaultGid);
          default = { };
          description = "Declarative directories created in the image with mode, uid, and gid.";
        };
        structureTest = mkOption {
          type = types.coercedTo structureTestItemType lib.singleton (types.listOf structureTestItemType);
          default = [ ];
          description = "container-structure-test configuration(s) as YAML path(s) or Nix attrset spec(s).";
        };
        smokeTest = mkOption {
          type = types.nullOr (
            types.submodule {
              options = {
                cmd = mkOption {
                  type = types.nullOr (types.listOf types.str);
                  default = null;
                  description = "Optional Cmd override when starting the smoke test container.";
                };
                env = mkOption {
                  type = types.attrsOf types.str;
                  default = { };
                  description = "Additional environment variables passed to the smoke test container.";
                };
                tmpfs = mkOption {
                  type = types.listOf (types.strMatching "^/.+");
                  default = [ ];
                  description = "Additional writable tmpfs mount paths (Config.Volumes and /tmp are mounted automatically).";
                };
                http = mkOption {
                  type = types.nullOr (
                    types.submodule {
                      options = {
                        port = mkOption {
                          type = types.port;
                          description = "Container TCP port to probe over HTTP.";
                        };
                        path = mkOption {
                          type = types.strMatching "^/.*";
                          default = "/";
                          description = "HTTP request path.";
                        };
                        expectedStatus = mkOption {
                          type = types.ints.positive;
                          default = 200;
                          description = "Expected HTTP status code.";
                        };
                      };
                    }
                  );
                  default = null;
                  description = "HTTP readiness check specification.";
                };
                tcp = mkOption {
                  type = types.nullOr types.port;
                  default = null;
                  description = "Container TCP port to probe for readiness.";
                };
                logPattern = mkOption {
                  type = types.nullOr types.nonEmptyStr;
                  default = null;
                  description = "Regex pattern expected in container logs for readiness.";
                };
                timeoutSeconds = mkOption {
                  type = types.ints.positive;
                  default = 30;
                  description = "Maximum seconds to wait for readiness.";
                };
                expectedStopExitCodes = mkOption {
                  type = types.listOf types.ints.unsigned;
                  default = [ 0 ];
                  description = "Acceptable container exit codes after graceful stop.";
                };
              };
            }
          );
          default = null;
          description = "Declarative runtime daemon smoke test (readiness + graceful shutdown under restricted PSS flags).";
        };
        healthcheck = mkOption {
          type = types.nullOr (
            types.submodule {
              options = {
                test = mkOption {
                  type = types.nonEmptyListOf types.str;
                  description = "OCI Healthcheck Test argv (e.g. [ \"CMD\" \"/bin/app\" \"--check\" ]).";
                };
                intervalSeconds = mkOption {
                  type = types.nullOr types.ints.positive;
                  default = 30;
                  description = "Interval between health checks in seconds.";
                };
                timeoutSeconds = mkOption {
                  type = types.nullOr types.ints.positive;
                  default = 5;
                  description = "Maximum time for a single health check to run in seconds.";
                };
                startPeriodSeconds = mkOption {
                  type = types.nullOr types.ints.unsigned;
                  default = null;
                  description = "Grace period for container initialization in seconds.";
                };
                retries = mkOption {
                  type = types.nullOr types.ints.positive;
                  default = 3;
                  description = "Consecutive failures needed to report unhealthy.";
                };
              };
            }
          );
          default = null;
          description = "Declarative OCI/Docker Healthcheck configuration (compiled to nanoseconds in config.Healthcheck).";
        };
        contents = mkOption {
          type = types.coercedTo types.package lib.singleton (types.listOf types.package);
          default = [ ];
          description = "Additional packages to include in the image.";
        };
        config = mkOption {
          type = ociConfigSubmodule;
          default = { };
          description = "OCI image runtime configuration (Entrypoint, Cmd, Env, ExposedPorts, Volumes, Labels, User, WorkingDir).";
        };
        meta = mkOption {
          type = metaSubmodule;
          default = { };
          description = "Additional derivation meta attributes (meta.platforms intersects across definitions).";
        };
        passthru = mkOption {
          type = passthruSubmodule;
          default = { };
          description = "Additional derivation passthru attributes (including custom passthru.tests).";
        };
        extraCommands = mkOption {
          type = types.lines;
          default = "";
          description = "Extra shell commands executed while assembling the customization layer.";
        };
        fakeRootCommands = mkOption {
          type = types.lines;
          default = "";
          description = "Extra shell commands executed under fakeroot.";
        };
        variants = mkOption {
          type = types.attrsOf types.raw;
          default = { };
          description = "Named container variants (<name>-<variant>) as module paths, functions, or attrsets inheriting from this base image.";
        };
      };
    };
in
{
  inherit mkImageModule;
}
