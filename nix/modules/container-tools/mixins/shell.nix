{ pkgs, ... }:
{
  config = {
    features = [ "shell" ];
    contents = with pkgs; [
      dockerTools.usrBinEnv
      dockerTools.binSh
      bash
      coreutils
    ];
    structureTest = [
      {
        _name = "shell";
        fileExistenceTests = [
          {
            name = "/bin/sh exists";
            path = "/bin/sh";
            shouldExist = true;
          }
          {
            name = "/usr/bin/env exists";
            path = "/usr/bin/env";
            shouldExist = true;
          }
        ];
      }
    ];
  };
}
