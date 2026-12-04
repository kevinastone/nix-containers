{ pkgs }:
{
  configDir = ./config-dir.nix;
  dinit = import ./dinit.nix { inherit pkgs; };
  dotnet = ./dotnet.nix;
  go = ./go.nix;
  python = ./python.nix;
  servarr = ./servarr.nix;
  shell = import ./shell.nix { inherit pkgs; };
  tzdata = import ./tzdata.nix { inherit pkgs; };
}
