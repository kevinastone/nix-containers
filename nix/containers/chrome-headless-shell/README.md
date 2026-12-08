# `chrome-headless-shell`

- **Image**: `ghcr.io/kevinastone/nix-containers/chrome-headless-shell`
- **Recipe**: [default.nix](default.nix)
- **Tests**: [structure-test.yaml](structure-test.yaml)

A minimal, shell-less, non-root (`65532:65532`), read-only-root-compatible OCI image for Chrome Headless Shell (from Playwright's Chrome for Testing build), running under `catatonit` as PID 1 and listening for Chrome DevTools Protocol (CDP) connections on loopback `127.0.0.1:9222`. Includes `curl` (`curlMinimal`) for loopback Kubernetes `exec` health probes (`curl -fsS http://127.0.0.1:9222/json/version`).

## Usage

Designed as a Kubernetes pod sidecar sharing pod loopback (`127.0.0.1:9222`) with an application container (such as [`peek`](../peek/README.md) via `TRACKING_CHROMIUM_CDP_URL=http://127.0.0.1:9222`):

```bash
docker run --rm --shm-size=1g \
  ghcr.io/kevinastone/nix-containers/chrome-headless-shell:main
```
