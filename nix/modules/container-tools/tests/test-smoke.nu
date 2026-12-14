# Start a container with its real Entrypoint/Cmd under restricted PSS flags,
# wait for readiness (HTTP, TCP, and/or log pattern), and verify graceful shutdown.
def check-http [host_port: string, cfg: record]: nothing -> bool {
    let url = $"http://127.0.0.1:($host_port)($cfg.path)"
    let res = (
        try {
            http get --allow-errors --full --max-time 2sec $url
        } catch {
            null
        }
    )
    if $res == null {
        false
    } else {
        $res.status == $cfg.expectedStatus
    }
}

def check-tcp [host_port: string]: nothing -> bool {
    (^nc -z 127.0.0.1 $host_port | complete).exit_code == 0
}

def resolve-host-port [runtime: string, cid: string, container_port: int]: nothing -> string {
    let out = (^$runtime port $cid $"($container_port)/tcp" | str trim)
    if ($out | is-empty) {
        error make {
            msg: $"Failed to resolve published host port for ($container_port)/tcp on ($cid)"
        }
    }
    $out | lines | first | split row ":" | last | str trim
}

def main [
    runtime: string # Container runtime (docker or podman)
    image: string # Loaded image reference
    --spec: path # Path to JSON smoke test specification
] {
    if $spec == null {
        error make {msg: "--spec is required"}
    }

    let cfg = open $spec
    let ro_flags = if $cfg.readOnlyRoot { ["--read-only"] } else { [] }
    let pss_flags = if $cfg.runAsNonRoot {
        [
            "--cap-drop=ALL"
            "--security-opt=no-new-privileges"
            "--pids-limit=512"
        ]
    } else {
        []
    }

    let extra_tmpfs = (
        [...$cfg.volumes ...$cfg.tmpfs]
        | where { $in != "/tmp" }
        | uniq
        | each {|p| [--tmpfs $"($p):rw,nosuid,nodev,size=64m"] }
        | flatten
    )

    let env_flags = (
        $cfg.env
        | transpose k v
        | each {|e| [-e $"($e.k)=($e.v)"] }
        | flatten
    )

    let target_port = if $cfg.http != null {
        $cfg.http.port
    } else if $cfg.tcp != null {
        $cfg.tcp
    } else {
        null
    }

    let port_flags = if $target_port != null {
        ["-p" $"127.0.0.1:0:($target_port)"]
    } else {
        []
    }

    let cmd_args = if $cfg.cmd != null { $cfg.cmd } else { [] }

    print $"Starting smoke test container for ($image)..."
    let cid = (
        ^$runtime run -d
        ...$ro_flags
        --tmpfs /tmp:rw,nosuid,nodev,size=64m
        ...$extra_tmpfs
        ...$pss_flags
        ...$port_flags
        ...$env_flags
        $image
        ...$cmd_args
        | str trim
    )

    try {
        let host_port = if $target_port != null {
            resolve-host-port $runtime $cid $target_port
        } else {
            ""
        }

        let deadline = (date now) + ($cfg.timeoutSeconds * 1sec)
        mut ready = false
        while (date now) < $deadline {
            let running = (^$runtime inspect --format '{{.State.Running}}' $cid | str trim)
            if $running != "true" {
                let logs = (^$runtime logs $cid | complete)
                error make {
                    msg: $"Smoke test container exited prematurely:\n($logs.stdout)\n($logs.stderr)"
                }
            }

            let http_ok = if $cfg.http != null {
                check-http $host_port $cfg.http
            } else {
                true
            }
            let tcp_ok = if $cfg.tcp != null {
                check-tcp $host_port
            } else {
                true
            }
            let log_ok = if $cfg.logPattern != null {
                let logs = (^$runtime logs $cid | complete)
                let combined = $"($logs.stdout)\n($logs.stderr)"
                $combined =~ $cfg.logPattern
            } else {
                true
            }

            if $http_ok and $tcp_ok and $log_ok {
                $ready = true
                break
            }
            sleep 500ms
        }

        if not $ready {
            let logs = (^$runtime logs $cid | complete)
            error make {
                msg: $"Smoke test timed out after ($cfg.timeoutSeconds)s:\n($logs.stdout)\n($logs.stderr)"
            }
        }

        print $"Smoke test readiness passed for ($image); stopping container..."
        ^$runtime stop --time 15 $cid | ignore

        let exit_code = (
            ^$runtime inspect --format '{{.State.ExitCode}}' $cid
            | str trim
            | into int
        )
        if ($cfg.expectedStopExitCodes | is-not-empty) and ($exit_code not-in $cfg.expectedStopExitCodes) {
            let logs = (^$runtime logs $cid | complete)
            error make {
                msg: $"Smoke test container exited with ($exit_code) on stop \(expected one of ($cfg.expectedStopExitCodes)\):\n($logs.stdout)\n($logs.stderr)"
            }
        }
        print $"Verified smoke test and graceful shutdown \(exit ($exit_code)\) on ($image)"
    } finally {
        ^$runtime rm -f $cid | complete | ignore
    }
}
