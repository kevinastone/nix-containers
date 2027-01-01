def to-sri [raw_hash: string]: nothing -> string {
    let converted = (^nix hash convert --hash-algo sha256 --to sri $raw_hash | complete)
    if $converted.exit_code == 0 {
        return ($converted.stdout | str trim)
    }
    ^nix hash to-sri --type sha256 $raw_hash | str trim
}

def gh-api [path: string] {
    let token = $env.GITHUB_TOKEN? | default ""
    let auth_args = if $token != "" {
        [-H $"Authorization: Bearer ($token)"]
    } else {
        []
    }
    with-retry 3 $"GitHub API ($path)" {
        ^curl -fsSL -H "Accept: application/vnd.github+json" ...$auth_args $"https://api.github.com/($path)"
        | from json
    }
}

def extract-fod-hash [expr: string]: nothing -> string {
    let res = (^nix build --impure --no-link --expr $expr | complete)
    let output = $"($res.stdout)\n($res.stderr)"
    let found = $output | parse --regex 'got:\s+(sha256-[A-Za-z0-9+/=]+)'
    if ($found | is-empty) {
        error make {msg: $"Failed to extract FOD hash from nix build output:\n($output)"}
    }
    $found | last | get capture0
}

def parse-dockerfile-value [dockerfile: string, pattern: string, label: string]: nothing -> string {
    let found = $dockerfile | parse --regex $pattern
    if ($found | is-empty) {
        error make {
            msg: $"Failed to parse ($label) from germondai/trawl apps/api/Dockerfile"
        }
    }
    $found | first | get capture0
}

# Update nix/packages/trawl/sources.json (TRAWL source, Camoufox, uBlock Origin, GeoLite2-City, and FOD hashes).
def main [
    --version: string = "" # Explicit germondai/trawl version (without leading 'v'); defaults to latest GitHub release
    --force # Recompute all hashes even when version is unchanged
] {
    let sources_path = "nix/packages/trawl/sources.json"
    if not ($sources_path | path exists) {
        error make {msg: $"Run from repository root: ($sources_path) not found"}
    }

    let current = (open $sources_path)
    let target_version = if $version != "" {
        $version | str trim --left --char 'v'
    } else {
        (
            gh-api "repos/germondai/trawl/releases/latest"
            | get tag_name
            | str trim --left --char 'v'
        )
    }

    let geolite_rev = (
        gh-api "repos/wp-statistics/GeoLite2-City/commits?per_page=1"
        | first
        | get sha
    )

    if (not $force) and ($target_version == $current.version) and ($geolite_rev == $current.geoLiteCity.rev) {
        print $"trawl is already up to date \(($target_version)\)"
        return
    }

    let geolite = if (not $force) and ($geolite_rev == $current.geoLiteCity.rev) {
        $current.geoLiteCity
    } else {
        print $"Updating GeoLite2-City ($current.geoLiteCity.rev | str substring 0..7) -> ($geolite_rev | str substring 0..7)..."
        let geolite_url = $"https://raw.githubusercontent.com/wp-statistics/GeoLite2-City/($geolite_rev)/GeoLite2-City.mmdb.gz"
        let geolite_hash = to-sri (^nix-prefetch-url $geolite_url | str trim)
        {rev: $geolite_rev, hash: $geolite_hash}
    }

    if (not $force) and ($target_version == $current.version) {
        let updated = $current | upsert geoLiteCity $geolite
        $"($updated | to json --indent 2)\n" | save --force $sources_path
        print $"Updated GeoLite2-City in ($sources_path) \(trawl ($target_version) unchanged\)"
        return
    }

    print $"Updating trawl ($current.version) -> ($target_version)..."

    let host_system = (linux-system)

    let tarball_url = $"https://github.com/germondai/trawl/archive/refs/tags/v($target_version).tar.gz"
    let prefetch_lines = (^nix-prefetch-url --unpack --print-path $tarball_url | lines)
    let src_hash = to-sri ($prefetch_lines | get 0 | str trim)
    let src_path = $prefetch_lines | get 1 | str trim

    let dockerfile = open --raw ($src_path | path join "apps/api/Dockerfile")

    let ubo_version = ((parse-dockerfile-value
        $dockerfile
        'ARG UBO_VERSION=([^\s]+)'
        "UBO_VERSION"
    ))
    let ubo_file_id = (
        (parse-dockerfile-value
            $dockerfile
            'ARG UBO_AMO_FILE_ID=([^\s]+)'
            "UBO_AMO_FILE_ID"
        )
    )
    let ubo_hex = (
        (parse-dockerfile-value
            $dockerfile
            'ARG UBO_SHA256=([0-9a-f]{64})'
            "UBO_SHA256"
        )
    )
    let ubo_hash = (to-sri $ubo_hex)

    let camoufox_meta = (
        $dockerfile
        | parse --regex 'amd64\)\s+ZIP="camoufox-([0-9.]+)-([^"-]+)-lin\.x86_64\.zip";\s+SHA256="([0-9a-f]{64})"'
    )
    if ($camoufox_meta | is-empty) {
        error make {
            msg: "Failed to parse amd64 Camoufox version/hash from apps/api/Dockerfile"
        }
    }
    let camoufox_version = $camoufox_meta | first | get capture0
    let camoufox_release = $camoufox_meta | first | get capture1
    let camoufox_x64_hash = to-sri ($camoufox_meta | first | get capture2)
    let camoufox_arm64_hex = (
        (parse-dockerfile-value
            $dockerfile
            'arm64\)\s+ZIP="[^"]+";\s+SHA256="([0-9a-f]{64})"'
            "arm64 Camoufox SHA256"
        )
    )
    let camoufox_arm64_hash = (to-sri $camoufox_arm64_hex)

    let src_expr = $"pkgs.fetchFromGitHub { owner = \"germondai\"; repo = \"trawl\"; tag = \"v($target_version)\"; hash = \"($src_hash)\"; }"

    print "Computing wafmeow vendorHash..."
    let wafmeow_hash = (extract-fod-hash $"
      let
        flake = builtins.getFlake \(toString ./.\);
        pkgs = flake.inputs.nixpkgs.legacyPackages.($host_system);
        trawlSrc = ($src_expr);
      in pkgs.callPackage ./nix/packages/trawl/wafmeow.nix {
        inherit trawlSrc;
        sources = {
          version = \"($target_version)\";
          wafmeowVendorHash = pkgs.lib.fakeHash;
        };
      }
    ")

    print "Computing trawl-node-modules hash for x86_64-linux..."
    let nm_x64_hash = (extract-fod-hash $"
      let
        flake = builtins.getFlake \(toString ./.\);
        pkgs = flake.inputs.nixpkgs.legacyPackages.($host_system);
        trawlSrc = ($src_expr);
      in pkgs.callPackage ./nix/packages/trawl/trawl-deps.nix {
        inherit trawlSrc;
        sources = { version = \"($target_version)\"; };
        bunCpu = \"x64\";
        outputHash = pkgs.lib.fakeHash;
      }
    ")

    print "Computing trawl-node-modules hash for aarch64-linux..."
    let nm_arm64_hash = (extract-fod-hash $"
      let
        flake = builtins.getFlake \(toString ./.\);
        pkgs = flake.inputs.nixpkgs.legacyPackages.($host_system);
        trawlSrc = ($src_expr);
      in pkgs.callPackage ./nix/packages/trawl/trawl-deps.nix {
        inherit trawlSrc;
        sources = { version = \"($target_version)\"; };
        bunCpu = \"arm64\";
        outputHash = pkgs.lib.fakeHash;
      }
    ")

    let updated = {
        version: $target_version
        srcHash: $src_hash
        wafmeowVendorHash: $wafmeow_hash
        nodeModules: {"x86_64-linux": $nm_x64_hash, "aarch64-linux": $nm_arm64_hash}
        camoufox: {
            version: $camoufox_version
            release: $camoufox_release
            hashes: {
                "x86_64-linux": $camoufox_x64_hash
                "aarch64-linux": $camoufox_arm64_hash
            }
        }
        ublockOrigin: {version: $ubo_version, amoFileId: $ubo_file_id, hash: $ubo_hash}
        geoLiteCity: $geolite
    }

    $"($updated | to json --indent 2)\n" | save --force $sources_path
    print $"Updated ($sources_path) to trawl ($target_version)"

    # When base trawl's version changes, also bump trawl-peek in the same transaction
    # so passthru.tests.peek validates both together (and update-packages rolls both back
    # atomically if universal-parcel-scraper has not caught up yet).
    if $target_version != $current.version {
        print "Syncing trawl-peek to latest universal-parcel-scraper commit..."
        ^nix eval --raw --impure --expr '(builtins.getFlake ("git+file://" + toString ./.)).outPath' | ignore
        ^nix-update --flake --system $host_system --version=branch --src-only $"legacyPackages.($host_system).updatePackages.trawl-peek"
    }
}
