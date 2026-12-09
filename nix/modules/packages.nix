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

  getUpdateScript = pkg: pkg.passthru.updateScript or pkg.updateScript or null;
  hasUpdateScript = pkg: lib.isDerivation pkg && getUpdateScript pkg != null;

  # Normalize any standard Nixpkgs `passthru.updateScript` form (derivation,
  # argv list such as `nix-update-script`, or `{ command = [...]; }`) into a
  # directly executable wrapper derivation.
  mkUpdateRunner =
    pkgs: name: pkg:
    let
      raw = getUpdateScript pkg;
      rawCmd = if builtins.isAttrs raw && !(lib.isDerivation raw) then raw.command else raw;
      cmd =
        if builtins.isList rawCmd then
          map (x: if lib.isDerivation x then lib.getExe x else toString x) rawCmd
        else if lib.isDerivation rawCmd then
          [ (lib.getExe rawCmd) ]
        else
          [ (toString rawCmd) ];
    in
    pkgs.writeShellScript "update-${name}" ''
      exec ${lib.escapeShellArgs cmd} "$@"
    '';

  updatePackages = withSystem "x86_64-linux" (
    { config, ... }: builtins.attrNames config.legacyPackages.updatePackages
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
        inherit updatePackages;
      };
    };

    perSystem =
      { pkgs, ... }:
      let
        updatable = lib.filterAttrs (_: hasUpdateScript) (packagesOverlay pkgs pkgs);
      in
      {
        legacyPackages = {
          updatePackages = updatable;
          updateRunners = lib.mapAttrs (mkUpdateRunner pkgs) updatable;
        };
      };
  };
}
