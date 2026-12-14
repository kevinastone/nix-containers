# Update locally defined custom packages via their `passthru.updateScript` with per-package fault isolation.
def main [
    ...packages: string # Specific package names to update (defaults to all flake.lib.updatePackages)
] {
    let dirty = (^git status --porcelain -- nix/ | str trim)
    if ($dirty | is-not-empty) {
        error make {
            msg: "Refusing to run update-packages with uncommitted changes under nix/. Commit or stash your changes first."
        }
    }

    let target_system = (linux-system)
    let host_system = (^nix eval --impure --raw --expr 'builtins.currentSystem' | str trim)
    let all_names = (^nix eval --json --system $target_system .#lib.updatePackages | from json)
    let requested = $packages | where { $in != "" }
    let names = if ($requested | is-empty) {
        $all_names
    } else {
        $requested
    }

    if ($names | is-empty) {
        print "No custom packages to update."
        return
    }

    # Nix 2.35+ `nix flake metadata` does not materialize the flake store path on disk;
    # force realization so `nix-update --flake` can evaluate it via `nix-instantiate`.
    ^nix eval --raw --impure --expr '(builtins.getFlake ("git+file://" + toString ./.)).outPath' | ignore

    mut succeeded = 0
    mut failures = []

    for name in $names {
        print $"Updating ($name)..."
        let attr = $"legacyPackages.($target_system).updatePackages.($name)"
        let meta_res = (
            ^nix eval --json $".#($attr)" --apply 'p: { name = p.name; pname = p.pname or p.name; version = p.version or ""; tests = builtins.attrNames (p.passthru.tests or p.tests or {}); }'
            | complete
        )
        let res = if $meta_res.exit_code != 0 {
            $meta_res
        } else {
            let meta = $meta_res.stdout | from json
            let build_res = (
                ^nix build $".#legacyPackages.($host_system).updateRunners.($name)" --no-link --print-out-paths
                | complete
            )
            if $build_res.exit_code != 0 {
                $build_res
            } else {
                let runner = $build_res.stdout | str trim
                let run_res = (
                    with-env {
                        UPDATE_NIX_FLAKE: "1"
                        UPDATE_NIX_ATTR_PATH: $attr
                        UPDATE_NIX_NAME: $meta.name
                        UPDATE_NIX_PNAME: $meta.pname
                        UPDATE_NIX_OLD_VERSION: $meta.version
                    } {
                        ^$runner | complete
                    }
                )
                if $run_res.exit_code != 0 {
                    $run_res
                } else if ($meta.tests | is-not-empty) and (^git diff --quiet -- nix/ | complete).exit_code != 0 {
                    let test_attrs = (
                        $meta.tests
                        | each {|test_name| $".#($attr).tests.($test_name)" }
                    )
                    ^nix build $".#($attr)" ...$test_attrs --no-link | complete
                } else {
                    $run_res
                }
            }
        }
        if $res.exit_code == 0 {
            ^git add -- nix/
            $succeeded = $succeeded + 1
        } else {
            ^git checkout -- nix/
            let err_msg = (
                [$res.stderr $res.stdout]
                | each { str trim }
                | where { $in != "" }
                | str join "\n"
            )
            print -e $"Warning: failed to update ($name):\n($err_msg)"
            $failures = ($failures | append {name: $name, error: $err_msg})
        }
    }

    ^git reset --quiet

    if $succeeded > 0 and (^git status --porcelain -- nix/ | str trim | is-not-empty) {
        ^nix fmt
        ^nix run .#update-readme
    }

    if ($failures | is-not-empty) {
        let items = (
            $failures
            | each {|f|
                [
                    $"<details><summary><code>($f.name)</code> update failed</summary>"
                    ""
                    "```text"
                    $f.error
                    "```"
                    ""
                    "</details>"
                ]
                | str join "\n"
            }
        )
        let summary = (
            [
                "### ⚠️ Failed Custom Package Updates"
                ""
                ...$items
                ""
            ]
            | str join "\n"
        )
        append-step-summary $summary

        if $succeeded == 0 {
            let msg = if ($failures | length) == 1 {
                $"Custom package update failed for ($failures.0.name)"
            } else {
                $"All ($failures | length) custom package updates failed"
            }
            error make {msg: $msg}
        }
    }
}
