# `silo-plugins`

- **Image**: `ghcr.io/kevinastone/nix-containers/silo-plugins`
- **Recipe**: [default.nix](default.nix) (variant of [`silo`](../README.md))
- **Tests**: [structure-test.yaml](structure-test.yaml)

Minimal variant of [`silo`](../README.md) that pre-packages all official first-party Silo plugin binaries from [`Silo-Server/silo-plugins`](https://github.com/Silo-Server/silo-plugins) under `/share/silo/plugins/<plugin_id>/<version>/plugin` (with `/share/silo/plugins/<plugin_id>/current` symlinks). For transcoding, OCR, backup tools, and hardware acceleration plus plugins, use [`silo-full-plugins`](../full-plugins/README.md).

- Metadata: `silo.tmdb`, `silo.tvdb`, `silo.mdblist`, `silo.sportarr`, `silo.audiobook-metadata`, `silo.ebook-metadata`, `silo.manga-metadata`
- Auth: `silo.auth.oidc`, `silo.auth.ldap`
- Markers & Integrations: `silo.theintrodb`, `silo.autoscan.arr`
- Watch Providers: `silo.watchprovider.floppy`, `silo.watchprovider.mdblist`, `silo.watchprovider.simkl`
