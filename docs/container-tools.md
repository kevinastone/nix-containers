# `containerTools` Reference

Every container recipe under `nix/containers/<name>/default.nix` calls `containerTools.buildLayeredImage`, a typed `lib.evalModules` wrapper around `pkgs.dockerTools.buildLayeredImage` defined in [`nix/modules/container-tools/`](../nix/modules/container-tools/schema.nix).

---

## Minimal Example

```nix
{
  containerTools,
  prometheus-nut-exporter,
}:
containerTools.buildLayeredImage {
  name = "prometheus-nut-exporter";
  package = prometheus-nut-exporter;
  category = "monitoring";
  config = {
    ExposedPorts = {
      "9199/tcp" = { };
    };
  };
  structureTest = ./structure-test.yaml;
}
```

Passing `package` automatically derives `name` (`package.pname`), `tag` (`package.version`), `description` (`package.meta.description`), `licenses` (SPDX expression from `package.meta.license`), `meta.platforms` (intersected across `package` and `contents` with `lib.platforms.unix`), `config.Entrypoint` (`[ (lib.getExe package) ]`), and includes `package` in the image contents.

---

## Options

### Metadata & Tagging

| Option | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `package` | `nullOr package` | `null` | Primary package used to derive defaults and runtime `Entrypoint`. |
| `name` | `str` | `package.pname` | OCI image repository name (`^[a-z0-9][a-z0-9._-]*$`, no `--`). |
| `tag` | `nonEmptyStr` | `package.version` | Primary OCI image version tag (expanded into SemVer tags in CI). |
| `category` | `enum` | `"utilities"` | Catalog grouping (`infrastructure`, `databases`, `networking`, `security`, `monitoring`, `media`, `productivity`, `utilities`). |
| `description` | `nullOr str` | `package.meta.description` | Sets `org.opencontainers.image.description` and catalog summary. |
| `source` | `nonEmptyStr` | Repo GitHub URL | Sets `org.opencontainers.image.source`. |
| `documentation` | `nullOr nonEmptyStr` | Container `README.md` URL | Sets `org.opencontainers.image.documentation` (auto-derived from the container or variant `README.md` during discovery). |
| `licenses` | `nullOr licenseType` | `package.meta.license` | SPDX string or Nixpkgs `lib.licenses` value(s) for `org.opencontainers.image.licenses`. |
| `extraTags` | `listOf str` | `[ ]` | Additional mutable tags published alongside SemVer tags and `:main`. |
| `features` | `listOf nonEmptyStr` | `[ ]` | Notable container traits or capabilities surfaced in the catalog `Features` column. |
| `meta.broken` | `bool` | `false` | Marks the image as broken, excluding it from discovery, packages, CI, and the catalog. |

### Users, Rootfs & Base Contents

| Option | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `runAsNonRoot` | `bool` | `true` | Configures a numeric `uid:gid` `Config.User`, creates `/etc/passwd` + `/etc/group` entries, and enables Kubernetes `restricted` PSS tests. |
| `readOnlyRoot` | `bool` | `true` | Declares read-only root filesystem compatibility and enforces `--read-only` in `restricted` PSS tests. |
| `user.name` | `nonEmptyStr` | `"nonroot"` | Primary non-root username when `runAsNonRoot = true`. |
| `user.uid` | `ints.positive` | `65532` | Primary numeric UID (`> 0`). |
| `user.gid` | `ints.positive` | `user.uid` | Primary numeric GID (`> 0`). |
| `user.home` | `nullOr str` | `"/home/${user.name}"` | Home directory created automatically and exported as `HOME` (unless `HOME` is overridden in `config.Env` or set to `null`). |
| `extraUsers.<name>` | `submodule` | `{ }` | Additional `/etc/passwd` + `/etc/group` users (`uid`, `gid`, `home`), e.g., privilege-dropping daemon accounts. |
| `dirs.<path>` | `submodule` | `{ }` | Declarative directories created in the image (`mode` default `"0755"`, `uid`/`gid` defaulting to the primary user or `0:0` when root). Writable `/tmp` (`1777`) is always created. |
| `includeCaCerts` | `bool` | `true` | Includes `dockerTools.caCertificates`. |
| `includeTzdata` | `bool` | `true` | Includes `tzdata` and sets `TZDIR` (unless overridden in `config.Env`), provided by the default-imported `tzdata` mixin. |
| `contents` | `package` or `listOf package` | `[ ]` | Additional runtime packages included in the image layers. |
| `extraCommands` | `lines` | `""` | Shell commands run while assembling the customization layer. |
| `fakeRootCommands` | `lines` | `""` | Shell commands run under `fakeroot` (ownership/special permissions). |

Any extra attributes accepted by `pkgs.dockerTools.buildLayeredImage` (such as `maxLayers`) pass through automatically.

### Runtime `config`

`config` maps to the OCI Image Configuration `config` object:

- **Scalar fields** (`Entrypoint`, `Cmd`, `User`, `WorkingDir`, `StopSignal`): Override defaults directly.
- **Additive fields** (`Env`, `ExposedPorts`, `Volumes`, `Labels`): Merge across base and variant definitions. Duplicate `KEY=VALUE` entries in `Env` are deduplicated with the last definition winning.
- **Declarative `healthcheck`** (`nullOr submodule`, default `null`): Accepts `test` (non-empty argv list), `intervalSeconds` (default `30`), `timeoutSeconds` (default `5`), `startPeriodSeconds` (default `null`), and `retries` (default `3`), compiled to nanoseconds in OCI `config.Healthcheck`.

### Testing (`structureTest`, `smokeTest` & `passthru.tests`)

- `structureTest` (`path`, `attrs`, or `listOf (path or attrs)`, default `[ ]`): Runs [`container-structure-test`](https://github.com/GoogleContainerTools/container-structure-test). Inline Nix attrsets automatically default `schemaVersion = "2.0.0"` and are rendered via `(pkgs.formats.yaml { }).generate` on the test host. `buildLayeredImage` automatically prepends a baseline rootfs test verifying `/tmp` (and, when `runAsNonRoot = true`, `Config.User` plus `${user.home}` ownership and permissions), so container `structure-test.yaml` files only need app-specific assertions. When `runAsNonRoot = true`, every `commandTests` entry (without root `setup`) is also re-executed under `--read-only --tmpfs /tmp --cap-drop=ALL --security-opt=no-new-privileges --pids-limit=512` (omitting `--read-only` when `readOnlyRoot = false`), enforcing exit codes as well as `expectedOutput`, `expectedError`, `excludedOutput`, and `excludedError` regexes for Kubernetes `restricted` Pod Security Standard compatibility.
- `smokeTest` (`nullOr submodule`, default `null`): Declarative runtime daemon test (`passthru.tests.smoke`) that starts the container's real `Entrypoint` + `Cmd` under restricted PSS flags (auto-mounting `tmpfs` for `/tmp`, `Config.Volumes`, and `smokeTest.tmpfs`), waits for `http` (`{ port, path, expectedStatus }`), `tcp` (`port`), and/or `logPattern` readiness, stops the container gracefully, and verifies `expectedStopExitCodes` (default `[ 0 ]`).
- `passthru.tests` (`attrsOf (nullOr package)`): Add custom test executables (`<bin> <runtime> <image>`) or set a built-in test (`oci`, `structure`, `restricted`, `smoke`) to `null` to disable it.

---

## Reusable Mixins (`imports` & `containerTools.mixins`)

Because `buildLayeredImage` evaluates configurations with `lib.evalModules`, any image or variant can compose reusable modules via `imports = [ ... ];` (`nix/modules/container-tools/mixins/`). Each built-in mixin also contributes its own `structureTest` assertions for the settings it configures:

| Mixin | Effect |
| :--- | :--- |
| `containerTools.mixins.catatonit` | Includes `catatonit`, restricts `meta.platforms` to Linux, wraps `config.Entrypoint` with `/bin/catatonit [extraArgs...] -- [command...]` (defaulting `catatonit.command` to `[ (lib.getExe package) ]`), and verifies it in `structureTest`. |
| `containerTools.mixins.configDir` | Creates `/config` (`dirs."/config"`), sets `WorkingDir = "/config"` (`mkDefault`) and `Volumes."/config"`, and verifies them in `structureTest`. |
| `containerTools.mixins.configHome` | Imports `configDir` and sets `HOME=/config`, `XDG_CONFIG_HOME=/config`, `XDG_DATA_HOME=/config`, and `XDG_CACHE_HOME=/tmp/.cache` (`mkBefore`) for containers with a writable `/config` volume, and verifies them in `structureTest`. |
| `containerTools.mixins.dinit` | Includes `dinit`, generates and validates (`dinit-check`) immutable service definitions from `dinit.services`, configures `dinit --container` as PID 1 (`socketPath` defaulting to `/tmp/dinitctl`), and verifies them in `structureTest`. |
| `containerTools.mixins.python` | Appends `PYTHONDONTWRITEBYTECODE=1` and `PYTHONUNBUFFERED=1` to `config.Env` (and verifies them in `structureTest`). |
| `containerTools.mixins.dotnet` | Appends `DOTNET_EnableDiagnostics=0` to `config.Env` (and verifies it in `structureTest`). |
| `containerTools.mixins.go` | Rebuilds `package` with `CGO_ENABLED=0` for a static pure-Go binary with no `glibc` runtime dependency (while reusing cached `go-modules`). |
| `containerTools.mixins.servarr` | Imports `configHome` and `dotnet`, and appends `<NAME>__UPDATE__MECHANISM=External` and `<NAME>__UPDATE__AUTOMATICALLY=false` to `config.Env` (and verifies them in `structureTest`). |
| `containerTools.mixins.shell` | Includes `bash`, `coreutils`, `/bin/sh`, and `/usr/bin/env`, marks the image as shell-enabled in the catalog, and verifies `/bin/sh` + `/usr/bin/env` in `structureTest`. |
| `containerTools.mixins.tmpHome` | Sets `HOME=/tmp`, `XDG_CACHE_HOME=/tmp/.cache`, and `XDG_CONFIG_HOME=/tmp/.config` (`mkBefore`) for read-only rootfs containers that need a writable home/cache dir, and verifies them in `structureTest`. |
| `containerTools.mixins.tzdata` | Imported by default; includes `tzdata` and sets `TZDIR` when `includeTzdata = true` (default). |

---

## Defining `variants`

`variants.<variant>` creates an image named `<name>-<variant>` (published to `ghcr.io/kevinastone/nix-containers/<name>-<variant>`) that inherits from the base image:

- **Inherited & overridable scalars**: `package`, `tag`, `category`, `description`, `source`, `documentation`, `licenses`, `runAsNonRoot`, `readOnlyRoot`, `user.*`, `includeCaCerts`, `includeTzdata`, `config.{Entrypoint,Cmd,User,WorkingDir,StopSignal}`, `dirs.<path>.*`, and `config.Labels.<key>` inherit via `lib.mkDefault`, so variants can override any of them directly without `lib.mkForce`.
- **Merged collections**: `contents`, `features`, `structureTest`, `extraTags`, `dirs`, `extraUsers`, `extraCommands`, `fakeRootCommands`, `config.{Env,ExposedPorts,Volumes,Labels}`, and `passthru.tests` merge automatically with the base image. (Use `lib.mkForce` in a variant only if you want to discard inherited list items.)

```nix
{
  containerTools,
  ffmpeg-headless,
}:
containerTools.buildLayeredImage {
  name = "ffmpeg";
  package = ffmpeg-headless;
  category = "media";
  description = "Minimal headless FFmpeg container";
  structureTest = ./structure-test.yaml;

  variants.argo = ./argo;
}
```
