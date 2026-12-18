{
  pkgs,
  ...
}:
{
  config = {
    package = pkgs.trawl-peek;
    description = "TRAWL browser scraping engine extended with universal-parcel-scraper carrier helpers and OCR solvers";
    config = {
      WorkingDir = "${pkgs.trawl-peek}/share/trawl";
      Env = [
        "LOG_LEVEL=warn"
        "BROWSER_BLOCK_ADS=false"
      ];
    };
    structureTest = ./structure-test.yaml;
  };
}
