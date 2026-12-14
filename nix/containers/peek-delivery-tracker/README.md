# `peek-delivery-tracker`

- **Image**: `ghcr.io/kevinastone/nix-containers/peek-delivery-tracker`
- **Recipe**: [default.nix](default.nix)
- **Tests**: [structure-test.yaml](structure-test.yaml)
- **Variants**: [`peek-delivery-tracker-chrome-shell`](chrome-shell/README.md) — bundles `chrome-headless-shell` and `catatonit` for deployments without a remote Chromium service

A minimal, non-root (`65532:65532`), read-only-root-compatible OCI image for [Peek](https://github.com/plhery/peek-delivery-tracker), built from upstream source with Nix (`nodejs_26` / `nodejs-slim_26`), bundled with `psql`, upstream SQL migrations, and the `peek-migrate` runner.

For browser-backed carrier lookups, connect to a remote Chromium instance via `TRACKING_CHROMIUM_CDP_URL` (e.g. `http://127.0.0.1:9222` or a `ws://` DevTools endpoint) rather than bundling Chromium in the image.

## Additions

- **[derive-supabase-keys.mjs](../../packages/peek-delivery-tracker/derive-supabase-keys.mjs):** Preloaded via `node --import` before `server.js` so that when `JWT_SECRET` is provided (e.g. from a cluster secret generator) and `SUPABASE_PUBLISHABLE_KEY` / `SUPABASE_SERVICE_ROLE_KEY` are unset, the `anon` and `service_role` HS256 JWTs are deterministically derived at startup. Explicit `SUPABASE_*_KEY` values always take precedence.
- **`peek-migrate` ([migrate.mjs](migrate.mjs)):** Standalone Node.js migration runner packaged at `/bin/peek-migrate` that waits for GoTrue's `auth` schema, serializes concurrent startups with a PostgreSQL advisory lock, and applies unapplied SQL files from `/share/peek/supabase/migrations` atomically via `psql`.

## Usage

```bash
# Run database migrations (e.g. Kubernetes initContainer)
docker run --rm \
  -e DATABASE_URL="postgres://postgres:...@postgres-rw:5432/peek" \
  --entrypoint peek-migrate \
  ghcr.io/kevinastone/nix-containers/peek-delivery-tracker:main

# Run the Peek web server and carrier sync worker (deriving Supabase JWTs from JWT_SECRET)
docker run --rm -p 3000:3000 \
  -e CANONICAL_ORIGIN="https://peek.example.com" \
  -e SUPABASE_URL="https://supabase.example.com" \
  -e SUPABASE_PUBLIC_URL="https://supabase.example.com" \
  -e JWT_SECRET="<shared-hs256-jwt-secret>" \
  -e AUTH_EMAIL_OTP_ENABLED="true" \
  ghcr.io/kevinastone/nix-containers/peek-delivery-tracker:main
```
