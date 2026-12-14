{ lib, dockerTools }:
let
  mkGroupLines =
    users:
    let
      byGid = lib.foldl' (
        acc: u:
        let
          gidStr = toString u.gid;
        in
        if acc ? ${gidStr} then acc else acc // { ${gidStr} = u.name; }
      ) { } users;
    in
    lib.mapAttrsToList (gidStr: name: "${name}:x:${gidStr}:") byGid;

  mkUsersNss =
    users:
    dockerTools.fakeNss.override {
      extraPasswdLines = map (
        u:
        "${u.name}:x:${toString u.uid}:${toString u.gid}:Non-root user:${
          if u.home != null then u.home else "/var/empty"
        }:/sbin/nologin"
      ) users;
      extraGroupLines = mkGroupLines users;
    };

  octalDigitToRwx = {
    "0" = "---";
    "1" = "--x";
    "2" = "-w-";
    "3" = "-wx";
    "4" = "r--";
    "5" = "r-x";
    "6" = "rw-";
    "7" = "rwx";
  };

  # Returns symbolic directory permissions (e.g. "drwxr-xr-x") for standard
  # 3/4-digit octal modes without special bits, or null when setuid/setgid/sticky
  # bits are set (Go's FileMode.String formats special bits differently from ls).
  octalToDirPerms =
    mode:
    let
      padded = if builtins.stringLength mode == 3 then "0${mode}" else mode;
      special = builtins.substring 0 1 padded;
      u = octalDigitToRwx.${builtins.substring 1 1 padded};
      g = octalDigitToRwx.${builtins.substring 2 1 padded};
      o = octalDigitToRwx.${builtins.substring 3 1 padded};
    in
    if special == "0" then "d${u}${g}${o}" else null;

  mkRootfs =
    {
      runAsNonRoot,
      user,
      extraUsers,
      dirs,
      extraCommands,
      fakeRootCommands,
    }:
    let
      allUsers = lib.optional runAsNonRoot user ++ builtins.attrValues extraUsers;

      userHomeDirs = builtins.listToAttrs (
        map (u: {
          name = u.home;
          value = {
            mode = "0755";
            inherit (u) uid gid;
          };
        }) (builtins.filter (u: u.home != null) allUsers)
      );

      defaultDirs = {
        "/tmp" = {
          mode = "1777";
          uid = 0;
          gid = 0;
        };
      }
      // userHomeDirs;

      resolvedDirs = lib.mapAttrs (
        path: spec:
        let
          clean = lib.removeSuffix "/" path;
        in
        assert lib.assertMsg (
          lib.hasPrefix "/" clean && clean != ""
        ) "containerTools: `dirs` key '${path}' must be a non-root absolute path";
        {
          path = clean;
          relPath = ".${clean}";
          inherit (spec) mode uid gid;
        }
      ) (defaultDirs // dirs);

      dirList = builtins.attrValues resolvedDirs;

      mkdirCommands = lib.optionalString (dirList != [ ]) (
        "mkdir -p " + lib.escapeShellArgs (map (d: d.relPath) dirList)
      );

      chmodCommands = lib.concatMapStringsSep "\n" (
        d: "chmod ${lib.escapeShellArg d.mode} ${lib.escapeShellArg d.relPath}"
      ) dirList;

      chownCommands = lib.concatMapStringsSep "\n" (
        d: "chown ${toString d.uid}:${toString d.gid} ${lib.escapeShellArg d.relPath}"
      ) dirList;
    in
    {
      inherit resolvedDirs;
      nss = lib.optional (allUsers != [ ]) (mkUsersNss allUsers);
      extraCommands = lib.concatStringsSep "\n" (
        lib.filter (s: s != "") [
          mkdirCommands
          extraCommands
        ]
      );
      fakeRootCommands = lib.concatStringsSep "\n" (
        lib.filter (s: s != "") [
          mkdirCommands
          chmodCommands
          chownCommands
          fakeRootCommands
        ]
      );
    };

  mkRootfsTest =
    {
      runAsNonRoot,
      resolvedDirs,
      imageUser,
    }:
    {
      _name = "rootfs";
      fileExistenceTests = lib.mapAttrsToList (
        _: dir:
        let
          permissions = octalToDirPerms dir.mode;
        in
        {
          name = "${dir.path} exists";
          inherit (dir) path uid gid;
          shouldExist = true;
        }
        // lib.optionalAttrs (permissions != null) {
          inherit permissions;
        }
      ) resolvedDirs;
    }
    // lib.optionalAttrs runAsNonRoot {
      metadataTest.user = imageUser;
    };
in
{
  inherit
    mkGroupLines
    mkRootfs
    mkRootfsTest
    octalToDirPerms
    ;
}
