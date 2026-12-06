{
  lib,
  pkgs,
  containersDir,
  containerDirs,
  containerTools,
  writeNuApplication,
}:
let
  resolvePaths =
    {
      sourceDir,
      variantKey ? null,
    }:
    let
      variantRel =
        if variantKey != null && builtins.pathExists (containersDir + "/${sourceDir}/${variantKey}") then
          "${sourceDir}/${variantKey}"
        else
          null;
      recipePath =
        if variantRel != null && builtins.pathExists (containersDir + "/${variantRel}/default.nix") then
          "nix/containers/${variantRel}/default.nix"
        else
          "nix/containers/${sourceDir}/default.nix";
      docPath =
        if variantRel != null && builtins.pathExists (containersDir + "/${variantRel}/README.md") then
          "nix/containers/${variantRel}/README.md"
        else if builtins.pathExists (containersDir + "/${sourceDir}/README.md") then
          "nix/containers/${sourceDir}/README.md"
        else
          recipePath;
    in
    {
      inherit docPath recipePath;
    };

  withOrigin =
    {
      sourceDir,
      variantKey ? null,
    }:
    drv:
    let
      paths = resolvePaths { inherit sourceDir variantKey; };
    in
    drv.overrideAttrs (old: {
      passthru = (old.passthru or { }) // {
        inherit sourceDir variantKey;
        inherit (paths) docPath recipePath;
      };
    });

  expandedEntries = lib.concatMap (
    dir:
    let
      dirContainerTools = containerTools // {
        buildLayeredImage = containerTools.mkBuildLayeredImage {
          defaultDocumentation =
            { cfg, variantKey }:
            let
              paths = resolvePaths {
                sourceDir = dir;
                inherit variantKey;
              };
            in
            "${lib.removeSuffix "/" cfg.source}/blob/main/${paths.docPath}";
        };
      };
      baseDrv =
        lib.callPackageWith (pkgs // { inherit writeNuApplication; }) (containersDir + "/${dir}")
          {
            containerTools = dirContainerTools;
          };
      baseName = baseDrv.imageName;
      variantEntries = lib.mapAttrsToList (variantKey: vDrv: {
        name = vDrv.imageName;
        value = withOrigin {
          sourceDir = dir;
          inherit variantKey;
        } vDrv;
      }) (baseDrv.variants or { });
    in
    assert lib.assertMsg (baseName == dir)
      "containers: base image name '${baseName}' in nix/containers/${dir}/default.nix must match directory '${dir}'";
    [
      {
        name = baseName;
        value = withOrigin { sourceDir = dir; } baseDrv;
      }
    ]
    ++ variantEntries
  ) containerDirs;

  entryNames = map (e: e.name) expandedEntries;

  allContainers =
    assert lib.assertMsg (
      builtins.length entryNames == builtins.length (lib.unique entryNames)
    ) "containers: duplicate container/variant names detected across nix/containers/*";
    builtins.listToAttrs expandedEntries;

  availableContainers = lib.filterAttrs (
    _: drv: lib.meta.availableOn pkgs.stdenv.hostPlatform drv
  ) allContainers;
in
{
  inherit allContainers availableContainers;
}
