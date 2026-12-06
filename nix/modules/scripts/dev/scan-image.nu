# Generate an SPDX SBOM with Syft (`nix-cataloger`) and scan for CVEs with Grype.
def main [
    archive: path = "./result" # Path to the built image archive (.tar.gz or .tar)
    --sbom-output: path # Optional output path for SPDX JSON SBOM
    --label: string = "" # Optional label for the GitHub Actions step summary heading
] {
    let archive = $archive | path expand
    if not ($archive | path exists) {
        error make {msg: $"Image archive not found: ($archive)"}
    }

    let tmp_dir = (mktemp -d)
    try {
        let tmp_syft = $tmp_dir | path join "sbom.syft.json"
        let scan_tar = if (is-gzip-file $archive) {
            let tmp_tar = $tmp_dir | path join "image.tar"
            ^gzip -cdf $archive | save --raw --force $tmp_tar
            $tmp_tar
        } else {
            $archive
        }

        let outputs = [
            "-o" $"syft-json=($tmp_syft)"
            ...(
                if $sbom_output != null { ["-o" $"spdx-json=($sbom_output | path expand)"] } else { [] }
            )
        ]
        ^syft scan $"docker-archive:($scan_tar)" ...$outputs -q

        let pkg_count = (
            open $tmp_syft
            | get -o artifacts
            | default []
            | length
        )
        let scan_out = (^grype $"sbom:($tmp_syft)" --by-cve -q | str trim)
        let title = if $label != "" {
            $label
        } else {
            $archive | path basename
        }

        print $"Cataloged ($pkg_count) packages in ($title)"
        print $scan_out

        append-step-summary (
            [
                $"### Vulnerability Scan: `($title)`"
                ""
                $"Cataloged **($pkg_count)** packages via Syft \(`nix-cataloger`\)."
                ""
                "```text"
                $scan_out
                "```"
                ""
            ]
            | str join "\n"
        )
    } finally {
        rm -rf $tmp_dir
    }
}
