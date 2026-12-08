{
  lib,
  withSystem,
  ...
}:
let
  packagesDir = ../packages;

  packagesOverlay =
    final: _prev:
    lib.packagesFromDirectoryRecursive {
      inherit (final) callPackage;
      directory = packagesDir;
    };

  isUpdatable = pkg: lib.isDerivation pkg && pkg ? src && !(pkg.passthru.skipUpdate or false);

  isGitHubPackage =
    pkg:
    lib.hasInfix "github.com" (pkg.src.url or (lib.head (pkg.src.urls or [ "" ])))
    || lib.hasInfix "github.com" (pkg.meta.homepage or "");

  mkSpec = name: pkg: {
    inherit name;
    args = pkg.nixUpdateArgs or (lib.optionals (isGitHubPackage pkg) [ "--use-github-releases" ]);
  };

  updatePackageSpecs = withSystem "x86_64-linux" (
    { config, ... }: lib.mapAttrsToList mkSpec config.legacyPackages.updatePackages
  );
in
{
  options.flake.lib = lib.mkOption {
    type = lib.types.lazyAttrsOf lib.types.raw;
    default = { };
    description = "Shared flake library attributes exported by repo modules.";
  };

  config = {
    flake = {
      overlays.packages = packagesOverlay;
      lib = {
        updatePackages = map (s: s.name) updatePackageSpecs;
        inherit updatePackageSpecs;
      };
    };

    perSystem =
      { pkgs, ... }:
      {
        legacyPackages.updatePackages = lib.filterAttrs (_: isUpdatable) (packagesOverlay pkgs pkgs);
      };
  };
}
