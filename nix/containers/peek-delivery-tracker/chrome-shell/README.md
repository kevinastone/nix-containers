# `peek-delivery-tracker-chrome-shell`

- **Image**: `ghcr.io/kevinastone/nix-containers/peek-delivery-tracker-chrome-shell`
- **Base**: [`peek-delivery-tracker`](../README.md)
- **Recipe**: [default.nix](default.nix)
- **Tests**: [../structure-test.yaml](../structure-test.yaml), [structure-test.yaml](structure-test.yaml)

Extends the [`peek-delivery-tracker`](../README.md) container with `chrome-headless-shell` (via `TRACKING_CHROMIUM_PATH`) and `catatonit` as PID 1 to reap orphaned browser helper processes for deployments that prefer a bundled headless Chromium instead of connecting to a remote browser via `TRACKING_CHROMIUM_CDP_URL`. Runs as numeric non-root user `65532:65532`.

## Usage

```bash
docker run --rm -p 3000:3000 \
  -e CANONICAL_ORIGIN="https://peek.example.com" \
  -e SUPABASE_URL="https://supabase.example.com" \
  -e SUPABASE_PUBLIC_URL="https://supabase.example.com" \
  -e JWT_SECRET="<shared-hs256-jwt-secret>" \
  -e AUTH_EMAIL_OTP_ENABLED="true" \
  ghcr.io/kevinastone/nix-containers/peek-delivery-tracker-chrome-shell:main
```
