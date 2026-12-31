{
  pkgs,
  ...
}:
{
  contents = [
    pkgs.silo-plugins
  ];

  structureTest = ./plugins/structure-test.yaml;
}
