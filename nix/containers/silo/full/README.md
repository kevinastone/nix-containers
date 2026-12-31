# `silo-full`

- **Image**: `ghcr.io/kevinastone/nix-containers/silo-full`
- **Recipe**: [default.nix](default.nix) (variant of [`silo`](../README.md))
- **Tests**: [structure-test.yaml](structure-test.yaml)

Full runtime variant of [`silo`](../README.md) matching upstream's `runtime_deps` (without omnibus PostgreSQL/Redis/Meilisearch):

- **Transcoding**: `ffmpeg` / `ffprobe`, Noto + CJK fonts (`fontconfig`), and on `amd64` Intel VA-API (`intel-media-driver`), oneVPL QSV (`vpl-gpu-rt`), OpenCL (`intel-compute-runtime`), and Mesa drivers
- **Backups**: PostgreSQL 18 `pg_dump` and `pg_restore` (without the PostgreSQL server closure)
- **Subtitle OCR**: `tesseract` with English traineddata (`eng`) for PGS bitmap subtitles
- **Jellyfin Web compat**: `node` (24.x), `npm`, and `git` with `NODE_OPTIONS=--use-openssl-ca`
