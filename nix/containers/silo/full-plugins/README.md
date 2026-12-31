# `silo-full-plugins`

- **Image**: `ghcr.io/kevinastone/nix-containers/silo-full-plugins`
- **Recipe**: [default.nix](default.nix) (variant of [`silo`](../README.md), combining [`silo-full`](../full/README.md) and [`silo-plugins`](../plugins/README.md))

Combines [`silo-full`](../full/README.md) (FFmpeg, PostgreSQL 18 backup tools, Tesseract OCR, Noto fonts, Node.js/Git, and `amd64` Intel hardware acceleration drivers) with [`silo-plugins`](../plugins/README.md) (all 14 official first-party Silo plugin binaries pre-packaged under `/share/silo/plugins`).
