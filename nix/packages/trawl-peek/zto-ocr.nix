{
  lib,
  fetchurl,
  python3,
  python3Packages,
  runCommand,
}:
let
  ddddocr = python3Packages.buildPythonPackage {
    pname = "ddddocr";
    version = "1.6.1";
    format = "wheel";

    src = python3Packages.fetchPypi {
      pname = "ddddocr";
      version = "1.6.1";
      format = "wheel";
      dist = "py3";
      python = "py3";
      hash = "sha256-x8cPSuLQM1RArosnLupIyfaIjs70Z4X+IxHwyXoTOTU=";
    };

    # Upstream installs ddddocr with --no-deps alongside curated opencv-python-headless/onnxruntime.
    dontCheckRuntimeDeps = true;

    meta = {
      description = "General-purpose CAPTCHA OCR library with bundled ONNX models";
      homepage = "https://github.com/sml2h3/ddddocr";
      license = lib.licenses.mit;
    };
  };

  rapidocr-onnxruntime = python3Packages.buildPythonPackage {
    pname = "rapidocr-onnxruntime";
    version = "1.4.4";
    format = "wheel";

    src = python3Packages.fetchPypi {
      pname = "rapidocr_onnxruntime";
      version = "1.4.4";
      format = "wheel";
      dist = "py3";
      python = "py3";
      hash = "sha256-lx19XyI6eoCGYiKd8e9piTgJ2EV9g05jc9OFS8F4LL8=";
    };

    dontCheckRuntimeDeps = true;

    meta = {
      description = "RapidOCR inference engine backed by ONNX Runtime";
      homepage = "https://github.com/RapidAI/RapidOCR";
      license = lib.licenses.asl20;
    };
  };

  yoloxModel = fetchurl {
    url = "https://github.com/Megvii-BaseDetection/YOLOX/releases/download/0.1.1rc0/yolox_m.onnx";
    hash = "sha256-If9s/etTsBO6wiSVmeVfAL/zz9/as37XpGIIGMHRWz8=";
  };

  yoloxLicense = fetchurl {
    url = "https://raw.githubusercontent.com/Megvii-BaseDetection/YOLOX/0.1.1rc0/LICENSE";
    hash = "sha256-V3wD1QXsgPZn6/luvQzE9oJcgXyhCI7jSMSKqr1RvZI=";
  };

  recaptchaImage = runCommand "trawl-recaptcha-image" { } ''
    mkdir -p "$out"
    install -m 0644 "${yoloxModel}" "$out/yolox_m.onnx"
    install -m 0644 "${yoloxLicense}" "$out/LICENSE"
  '';

  pythonEnv = python3.withPackages (ps: [
    ps.numpy
    ps.onnxruntime
    ps.opencv-python-headless
    ps.pillow
    ps.pyclipper
    ps.pyyaml
    ps.shapely
    ps.six
    ps.tqdm
    ddddocr
    rapidocr-onnxruntime
  ]);
in
{
  inherit pythonEnv recaptchaImage;
}
