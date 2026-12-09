# `trawl-peek`

- **Image**: `ghcr.io/kevinastone/nix-containers/trawl-peek`
- **Base**: [`trawl`](../README.md)
- **Recipe**: [default.nix](default.nix)
- **Tests**: [../structure-test.yaml](../structure-test.yaml), [structure-test.yaml](structure-test.yaml)

Extends the [`trawl`](../README.md) container with the carrier helpers, `install.mjs` patches, Python OCR/ONNX environment (`ddddocr`, `rapidocr-onnxruntime`, OpenCV, ONNX Runtime), and `yolox_m.onnx` detector from [`plhery/universal-parcel-scraper`](https://github.com/plhery/universal-parcel-scraper/tree/main/trawl) for [Peek](../../peek-delivery-tracker/README.md)'s `FLARESOLVERR_URL`. Runs as numeric non-root user `65532:65532` with a read-only root filesystem.

## Runtime Notes

- Listens on port `8191` and serves `/health` and `/metrics` (wire into Peek via `FLARESOLVERR_URL`).
- Defaults to `LOG_LEVEL=warn` and `BROWSER_BLOCK_ADS=false`, with `PROXY_URL` unset.
- Mount `/tmp` and `/dev/shm` (recommended `1Gi` memory-backed `emptyDir`) and configure `terminationGracePeriodSeconds` > `45` (e.g. `75`) in Kubernetes so Camoufox browser pools drain cleanly on shutdown.

## Usage

```bash
docker run --rm -p 8191:8191 \
  --shm-size=1g \
  --read-only \
  --tmpfs /tmp:rw,nosuid,nodev,size=256m \
  ghcr.io/kevinastone/nix-containers/trawl-peek:main
```
