{
  flake.overlays.packages =
    final: _prev:
    final.lib.packagesFromDirectoryRecursive {
      inherit (final) callPackage;
      directory = ../packages;
    };
}
