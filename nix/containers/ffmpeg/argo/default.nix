{
  pkgs,
  containerTools,
  ...
}:
let
  argo-ffmpeg-progress = pkgs.writeShellApplication {
    name = "argo-ffmpeg-progress";
    runtimeInputs = [ pkgs.gawk ];
    text = builtins.readFile ./argo-ffmpeg-progress.sh;
  };
in
{
  imports = [ containerTools.mixins.shell ];
  description = "Minimal FFmpeg container with Argo Workflows progress reporting";
  contents = [
    pkgs.jq
    argo-ffmpeg-progress
  ];
  structureTest = ./structure-test.yaml;
}
