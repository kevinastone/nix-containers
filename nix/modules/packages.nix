{ lib, ... }:
{
  flake.overlays.packages =
    final: _prev:
    lib.packagesFromDirectoryRecursive {
      inherit (final) callPackage;
      directory = ../packages;
    };
}
