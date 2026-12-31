# `silo`

- **Image**: `ghcr.io/kevinastone/nix-containers/silo`
- **Recipe**: [default.nix](default.nix)
- **Tests**: [structure-test.yaml](structure-test.yaml)
- **Variants**:
  - [`silo-plugins`](plugins/README.md) — minimal `silo` plus all official first-party plugins pre-packaged under `/share/silo/plugins`
  - [`silo-full`](full/README.md) — adds FFmpeg, PostgreSQL 18 backup tools, Tesseract OCR, Noto fonts, Node.js/Git, and `amd64` Intel hardware acceleration drivers
  - [`silo-full-plugins`](full-plugins/README.md) — `silo-full` plus all official first-party plugins pre-packaged under `/share/silo/plugins`

A minimal, non-root (`65532:65532`), read-only-root-compatible OCI image for [Silo](https://github.com/Silo-Server/silo-server), built from upstream source with Nix (`go` + `libvips` + React/Vite web UI). Unlike upstream's omnibus image, PostgreSQL (with `pgvector`), Redis, and Meilisearch are expected to run as separate services.

The base `silo` image contains only the `silo` server binary (with embedded web UI and `libvips` artwork processing) and `SILO_PLUGIN_CACHE_DIR=/var/lib/silo/plugins` (`0700`) for Silo's native Sigstore-verified plugin catalog. It is ideal for direct-play deployments, API-only replicas delegating transcoding to remote transcode nodes (`MODE=transcode`), or proxy nodes (`MODE=proxy`).

## Usage

```bash
docker run --rm \
  -p 8080:8080 \
  -p 8096:8096 \
  -p 13378:13378 \
  -e DATABASE_URL="postgres://silo:silo@postgres:5432/silo?sslmode=disable" \
  -e SECRET_KEY="$(openssl rand -base64 48)" \
  -v silo-data:/var/lib/silo \
  -v /srv/media:/mnt/media:ro \
  ghcr.io/kevinastone/nix-containers/silo:main
```
