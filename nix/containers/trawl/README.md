# `trawl`

- **Image**: `ghcr.io/kevinastone/nix-containers/trawl`
- **Recipe**: [default.nix](default.nix)
- **Tests**: [structure-test.yaml](structure-test.yaml)
- **Variants**: [`trawl-peek`](peek/README.md) — layers [`plhery/universal-parcel-scraper`](https://github.com/plhery/universal-parcel-scraper/tree/main/trawl) carrier helpers, Python OCR/ONNX solvers, and `yolox_m.onnx` onto `trawl`

A non-root (`65532:65532`), read-only-root-compatible OCI image for [TRAWL](https://github.com/germondai/trawl), built from upstream source with Nix. Bundles the Bun runtime, pinned Camoufox with the eMudhra OneCRL revocation backport, baked `GeoLite2-City.mmdb`, uBlock Origin, `trawl-waf`, `libpowsolve.so`, `ffmpeg-headless`, `Xvfb`, and `catatonit`.

## Runtime Notes

- Listens on port `8191` and serves `/health`, `/metrics`, and FlareSolverr-compatible `/v1`.
- Mount `/tmp` and `/dev/shm` (recommended `1Gi` memory-backed `emptyDir`) and configure `terminationGracePeriodSeconds` > `45` (e.g. `75`) in Kubernetes so Camoufox browser pools drain cleanly on shutdown.

## Usage

```bash
docker run --rm -p 8191:8191 \
  --shm-size=1g \
  --read-only \
  --tmpfs /tmp:rw,nosuid,nodev,size=256m \
  ghcr.io/kevinastone/nix-containers/trawl:main
```
