# `busybox`

- **Image**: `ghcr.io/kevinastone/nix-containers/busybox`
- **Recipe**: [default.nix](default.nix)
- **Tests**: [structure-test.yaml](structure-test.yaml)

A minimal, non-root (`65532:65532`) [BusyBox](https://busybox.net/) container built from `nixpkgs`'s static musl `pkgsStatic.busybox` package. Useful for lightweight Kubernetes initContainers, CronJobs, and debugging tasks.

## Usage

```bash
# Start an interactive shell
docker run --rm -it ghcr.io/kevinastone/nix-containers/busybox:main

# Run a one-off command
docker run --rm ghcr.io/kevinastone/nix-containers/busybox:main sh -c 'echo hello'
```
