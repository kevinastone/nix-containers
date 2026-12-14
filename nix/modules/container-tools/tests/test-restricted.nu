# Verify Kubernetes restricted Pod Security Standard compatibility on a loaded image.
def main [
    runtime: string # Container runtime (docker or podman)
    image: string # Loaded image reference
    --writable-root # Skip --read-only flag when readOnlyRoot = false
    --timeout: int = 120 # Per-command timeout in seconds
    ...configs: path # Optional container-structure-test YAML(s) whose commandTests are run restricted
] {
    let user = (
        ^$runtime inspect $image
        | from json
        | first
        | get -o Config.User
        | default ""
        | str trim
    )
    let uid = try {
        $user | split row ":" | first | into int
    } catch {
        null
    }
    if $uid == null or $uid <= 0 {
        error make {
            msg: $"Restricted PSS check failed: image ($image) must set a numeric non-zero UID in Config.User \(got '($user)'\)"
        }
    }
    print $"Verified numeric non-root UID ($uid) \(User='($user)'\) on ($image)"

    if ($configs | is-empty) {
        return
    }

    let tests = (
        $configs
        | each {|c| open ($c | path expand) | get -o commandTests | default [] }
        | flatten
    )
    for test in $tests {
        if (($test | get -o setup | default []) | is-not-empty) {
            print $"Skipping restricted run for '($test.name)' \(uses setup commands\)"
            continue
        }

        let env_flags = (
            $test
            | get -o envVars
            | default []
            | each {|e| [-e $"($e.key)=($e.value)"] }
            | flatten
        )
        let args = $test | get -o args | default []
        let expected_code = $test | get -o exitCode | default 0

        let ro_flags = if $writable_root { [] } else { ["--read-only"] }
        let cname = $"restricted-(random chars --length 12)"

        print $"Running restricted PSS test '($test.name)'..."
        let res = try {
            (
                ^timeout -k 10s $"($timeout)s"
                $runtime run --rm
                --name $cname
                ...$ro_flags
                --tmpfs /tmp:rw,nosuid,nodev,size=64m
                --cap-drop=ALL
                --security-opt=no-new-privileges
                --pids-limit=512
                ...$env_flags
                --entrypoint $test.command
                $image
                ...$args
                | complete
            )
        } finally {
            ^$runtime rm -f $cname | complete | ignore
        }
        if $res.exit_code == 124 {
            error make {
                msg: $"Restricted PSS test '($test.name)' timed out after ($timeout)s:\n($res.stdout)\n($res.stderr)"
            }
        }
        if $res.exit_code != $expected_code {
            error make {
                msg: $"Restricted PSS test '($test.name)' failed \(exit ($res.exit_code), expected ($expected_code)\):\n($res.stdout)\n($res.stderr)"
            }
        }
        for pat in ($test | get -o expectedOutput | default []) {
            if not ($res.stdout =~ $pat) {
                error make {
                    msg: $"Restricted PSS test '($test.name)' stdout did not match expected regex '($pat)':\n($res.stdout)"
                }
            }
        }
        for pat in ($test | get -o expectedError | default []) {
            if not ($res.stderr =~ $pat) {
                error make {
                    msg: $"Restricted PSS test '($test.name)' stderr did not match expected regex '($pat)':\n($res.stderr)"
                }
            }
        }
        for pat in ($test | get -o excludedOutput | default []) {
            if $res.stdout =~ $pat {
                error make {
                    msg: $"Restricted PSS test '($test.name)' stdout matched excluded regex '($pat)':\n($res.stdout)"
                }
            }
        }
        for pat in ($test | get -o excludedError | default []) {
            if $res.stderr =~ $pat {
                error make {
                    msg: $"Restricted PSS test '($test.name)' stderr matched excluded regex '($pat)':\n($res.stderr)"
                }
            }
        }
    }
}
