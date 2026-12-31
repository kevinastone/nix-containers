{
  lib,
  pkgs,
  ...
}:
let
  tesseract-eng = pkgs.tesseract5.override {
    enableLanguages = [ "eng" ];
  };

  fontsConf = pkgs.makeFontsConf {
    fontDirectories = [
      pkgs.noto-fonts
      pkgs.noto-fonts-cjk-sans
    ];
  };

  isX86_64 = pkgs.stdenv.hostPlatform.isx86_64;

  hwAccelPackages = lib.optionals isX86_64 [
    pkgs.intel-compute-runtime
    pkgs.intel-media-driver
    pkgs.libva
    pkgs.libvpl
    pkgs.mesa
    pkgs.ocl-icd
    pkgs.vpl-gpu-rt
  ];

  hwAccelEnv = lib.optionals isX86_64 [
    "LIBVA_DRIVERS_PATH=${pkgs.intel-media-driver}/lib/dri:${pkgs.mesa}/lib/dri"
    "OCL_ICD_VENDORS=${pkgs.intel-compute-runtime}/etc/OpenCL/vendors"
    "ONEVPL_SEARCH_PATH=${pkgs.vpl-gpu-rt}/lib"
  ];
in
{
  config = {
    dirs = {
      "/tmp/silo-transcode" = { };
      "/var/lib/silo/compat/jellyfin-web" = { };
    };

    contents = [
      pkgs.ffmpeg-headless
      pkgs.fontconfig
      pkgs.gitMinimal
      pkgs.nodejs_24
      pkgs.noto-fonts
      pkgs.noto-fonts-cjk-sans
      pkgs.pg-backup-tools
      tesseract-eng
    ]
    ++ hwAccelPackages;

    config.Env = [
      "NODE_OPTIONS=--use-openssl-ca"
      "FONTCONFIG_FILE=${fontsConf}"
    ]
    ++ hwAccelEnv;

    structureTest = ./full/structure-test.yaml;
  };
}
