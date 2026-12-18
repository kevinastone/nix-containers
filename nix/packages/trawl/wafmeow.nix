{
  lib,
  buildGoModule,
  trawlSrc,
  sources,
}:
buildGoModule {
  pname = "trawl-waf";
  inherit (sources) version;
  src = trawlSrc;
  modRoot = "tools/wafmeow";
  proxyVendor = true;
  vendorHash = sources.wafmeowVendorHash;

  env.CGO_ENABLED = 0;
  ldflags = [
    "-s"
    "-w"
  ];

  installPhase = ''
    runHook preInstall

    waf_module=$(go list -m -f '{{.Dir}}' github.com/Lu1sDV/wafmeow/v3)
    mkdir -p "$out"
    install -m 0755 "$GOPATH/bin/wafmeow" "$out/trawl-waf"
    install -m 0644 "$waf_module/cmd/wafmeow/resources/waf-fingerprints.json" "$out/waf-fingerprints.json"
    install -m 0644 "$waf_module/LICENSE.md" "$out/LICENSE"

    runHook postInstall
  '';

  meta = {
    description = "Offline WAF fingerprint classifier helper for TRAWL";
    homepage = "https://github.com/germondai/trawl";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
  };
}
