# Discover custom packages to update and output a GitHub Actions matrix.
def main [
    ...packages: string # Optional specific package names to include (defaults to all flake.lib.updatePackages)
    --github-output: path # Optional $GITHUB_OUTPUT file path
] {
    let system = (linux-system)
    let all_names = (^nix eval --json --system $system .#lib.updatePackages | from json)
    let requested = $packages | where { $in != "" }
    let names = if ($requested | is-empty) {
        $all_names
    } else {
        $requested
    }

    let entries = $names | each {|name| {package: $name} }
    let result = {
        matrix: $entries
        has_packages: ($entries | is-not-empty)
    }

    if $github_output != null {
        append-github-output $github_output {
            matrix: ($result.matrix | to json -r)
            has_packages: $result.has_packages
        }
    } else {
        $result | to json -r
    }
}
