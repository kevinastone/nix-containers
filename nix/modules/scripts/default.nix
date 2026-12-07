{ config, ... }:
let
  inherit (config.flake.lib) catalog;
  sharedLib = [ ./lib.nu ];
in
{
  perSystem =
    { pkgs, writeNuApplication, ... }:
    let
      catalogFile = pkgs.writeText "catalog.json" (builtins.toJSON catalog);

      dive-archive = pkgs.writeShellApplication {
        name = "dive-archive";
        runtimeInputs = with pkgs; [
          coreutils
          dive
          gzip
        ];
        text = ''
          archive="''${1:-result}"
          if [ "$#" -gt 0 ]; then
            shift
          fi
          if [ "$(od -An -N2 -tx1 "$archive" | tr -d ' \n')" = "1f8b" ]; then
            dive --source docker-archive <(gzip -cdf "$archive") "$@"
          else
            dive --source docker-archive "$archive" "$@"
          fi
        '';
      };

      update-readme = writeNuApplication {
        name = "update-readme";
        file = ./dev/update-readme.nu;
        extraArgs = [
          "--add-flags"
          "--catalog-json"
          "--add-flags"
          "${catalogFile}"
        ];
      };

      ciPackages = {
        ci-matrix = writeNuApplication {
          name = "ci-matrix";
          file = ./ci/ci-matrix.nu;
          includes = sharedLib;
          runtimeInputs = [ pkgs.regctl ];
        };

        discover-update-packages = writeNuApplication {
          name = "discover-update-packages";
          file = ./ci/discover-update-packages.nu;
          includes = sharedLib;
        };

        flake-update-report = writeNuApplication {
          name = "flake-update-report";
          file = ./ci/flake-update-report.nu;
          includes = sharedLib;
          runtimeInputs = with pkgs; [
            gh
            git
            nvd
          ];
        };

        push-multiarch = writeNuApplication {
          name = "push-multiarch";
          file = ./ci/push-multiarch.nu;
          includes = sharedLib;
          runtimeInputs = [ pkgs.regctl ];
        };

        update-packages = writeNuApplication {
          name = "update-packages";
          file = ./ci/update-packages.nu;
          includes = sharedLib;
          runtimeInputs = with pkgs; [
            git
            nix-update
          ];
        };
      };

      devPackages = {
        inherit dive-archive update-readme;

        inspect-image = writeNuApplication {
          name = "inspect-image";
          file = ./dev/inspect-image.nu;
          includes = sharedLib;
          runtimeInputs = [
            dive-archive
            pkgs.coreutils
            pkgs.git
            pkgs.nvd
          ];
        };

        new-container = writeNuApplication {
          name = "new-container";
          file = ./dev/new-container.nu;
        };

        scan-image = writeNuApplication {
          name = "scan-image";
          file = ./dev/scan-image.nu;
          includes = sharedLib;
          runtimeInputs = with pkgs; [
            coreutils
            grype
            gzip
            syft
          ];
        };
      };
    in
    {
      packages = ciPackages // devPackages;

      checks.readme-catalog = pkgs.runCommand "check-readme-catalog" { } ''
        ${pkgs.lib.getExe update-readme} --check ${../../../README.md}
        touch "$out"
      '';
    };
}
