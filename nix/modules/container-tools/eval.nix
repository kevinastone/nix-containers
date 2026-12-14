{
  lib,
  oci,
  mkImageModule,
  pkgs,
  containerTools,
  defaultModules ? [ ],
  defaultDocumentation ? null,
}:
let
  isPlainAttrs = v: builtins.isAttrs v && !(lib.isDerivation v) && (v._type or null) == null;

  isAdditiveType =
    t:
    t.name == "listOf"
    || t.name == "separatedString"
    || t.name == "platforms"
    || (t.name == "coercedTo" && isAdditiveType t.nestedTypes.finalType)
    || (t.name == "nullOr" && t.nestedTypes.elemType.name == "platforms");

  wrapByType =
    t: val:
    if (val._type or null) != null || isAdditiveType t then
      val
    else if t.name == "submodule" && isPlainAttrs val then
      wrapByOptTree (t.getSubOptions [ ]) val
    else if t.name == "attrsOf" && isPlainAttrs val then
      lib.mapAttrs (_: wrapByType t.nestedTypes.elemType) val
    else
      lib.mkDefault val;

  wrapByOptTree =
    optTree: attrSet:
    lib.mapAttrs (
      k: v:
      if optTree ? ${k} then
        let
          node = optTree.${k};
        in
        if lib.isOption node then
          wrapByType node.type v
        else if builtins.isAttrs node && isPlainAttrs v then
          wrapByOptTree node v
        else
          lib.mkDefault v
      else
        lib.mkDefault v
    ) attrSet;

  toVariantBaseArgs =
    baseOpts: variantDefaultName: baseArgs:
    let
      stripped = removeAttrs baseArgs [
        "imports"
        "name"
        "variants"
      ];
    in
    wrapByOptTree baseOpts stripped
    // {
      name = lib.mkDefault variantDefaultName;
    };

  cleanCallPackageAttrs =
    attrs:
    removeAttrs attrs [
      "override"
      "overrideDerivation"
    ];

  normalizeVariantModule =
    raw:
    if builtins.isAttrs raw then
      let
        cleaned = cleanCallPackageAttrs raw;
      in
      {
        imports = cleaned.imports or [ ];
        config = removeAttrs cleaned [ "imports" ];
      }
    else
      raw;

  evalSingleConfig =
    {
      modules,
      variantKey ? null,
    }:
    let
      evaluated = lib.evalModules {
        specialArgs = {
          inherit pkgs containerTools;
        };
        modules = [
          (mkImageModule {
            inherit (oci) defaultSource formatLicenses packageLicense;
            defaultDocumentation =
              if defaultDocumentation != null then
                cfg: defaultDocumentation { inherit cfg variantKey; }
              else
                null;
          })
        ]
        ++ defaultModules
        ++ modules;
      };
      cfg = evaluated.config;
      opts = evaluated.options;
      isDefaultOverride =
        v: (v._type or null) == "override" && v.priority >= lib.modules.defaultOverridePriority;
      hasExplicitUser =
        opts.user.isDefined
        && lib.any (
          def:
          if isPlainAttrs def then
            lib.any (v: !(isDefaultOverride v)) (builtins.attrValues def)
          else
            !(isDefaultOverride def)
        ) opts.user.definitions;
      passthroughArgs = removeAttrs cfg ([ "_module" ] ++ builtins.attrNames opts);
      allUsers = lib.optional cfg.runAsNonRoot cfg.user ++ builtins.attrValues cfg.extraUsers;
      allUserNames = map (u: u.name) allUsers;
      allUids = map (u: u.uid) allUsers;
    in
    assert lib.assertMsg (
      !(lib.hasInfix "--" cfg.name)
    ) "containerTools: `name` ('${cfg.name}') cannot contain '--'";
    assert lib.assertMsg (
      cfg.runAsNonRoot || !hasExplicitUser
    ) "containerTools: `user` cannot be set when `runAsNonRoot = false` (use `extraUsers` instead)";
    assert lib.assertMsg (
      builtins.length allUserNames == builtins.length (lib.unique allUserNames)
    ) "containerTools: duplicate usernames across `user` and `extraUsers`";
    assert lib.assertMsg (
      builtins.length allUids == builtins.length (lib.unique allUids)
    ) "containerTools: duplicate UIDs across `user` and `extraUsers`";
    {
      inherit cfg opts passthroughArgs;
    };
in
args:
let
  cleanArgs = cleanCallPackageAttrs args;

  base = evalSingleConfig {
    modules = (cleanArgs.imports or [ ]) ++ [
      {
        config = removeAttrs cleanArgs [ "imports" ];
      }
    ];
  };

  variants = lib.mapAttrs (
    variantName: rawVariantModule:
    let
      vEval = evalSingleConfig {
        variantKey = variantName;
        modules =
          (cleanArgs.imports or [ ])
          ++ [
            {
              config = toVariantBaseArgs base.opts "${base.cfg.name}-${variantName}" cleanArgs;
            }
          ]
          ++ [ (normalizeVariantModule rawVariantModule) ];
      };
    in
    assert lib.assertMsg (
      builtins.match "^[a-z0-9][a-z0-9._-]*$" variantName != null && !(lib.hasInfix "--" variantName)
    ) "containerTools: invalid variant name '${variantName}'";
    assert lib.assertMsg (
      vEval.cfg.variants == { }
    ) "containerTools: nested `variants` inside variant '${variantName}' are not supported";
    vEval
  ) base.cfg.variants;
in
removeAttrs base [ "opts" ] // { inherit variants; }
