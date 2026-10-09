# Adapter for <member>. Contract: runner/contract.md. Written by /localize, tested by conformance.ps1.
# CLI: <cli> <version>, probed <date>.
# Probe notes (one line each, from references/cli-probe-checklist.md):
#   - ...

# Builds the command. $request has Prompt, Dir, Session, Model and Extra.
function New-MemberCommand($request) {
    $a = @()                                          # one-shot, unattended full-permission and JSON-output flags
    if ($request.Session) { $a += @() }               # the flag that continues a session by id
    if ($request.Model) { $a += @() }                 # the flag that chooses the model
    $a += @($request.Extra)
    @{ Exe = '<cli>'; Args = $a; Stdin = $request.Prompt; Env = @{} }
}

# Reads what the CLI printed: the final answer only, the session id, or a short error.
function Read-MemberOutput([string]$stdout, [string]$stderr, [int]$exitCode) {
    $answer = ''; $session = ''; $err = ''
    # Find the answer and the session id in $stdout (prefer the CLI's JSON output).
    if (-not $answer) { $err = "No answer (exit code $exitCode)." }
    @{ Answer = $answer; Session = $session; Error = $err }
}

# Checks the CLI without sending a prompt.
function Test-Member {
    $c = Get-Command '<cli>' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    $version = ''
    if ($c) { $version = "$(& $c.Source --version 2>$null)".Trim() }
    @{ Installed = [bool]$c; Version = $version; Supports = @{ Session = $true; Model = $true } }
}

# Optional: only for CLIs that refuse folders they don't trust. These are the only functions
# that may change the CLI's own settings, and the runner uses them only if the user turned auto-trust on.
# function Grant-MemberTrust([string]$dir) { }
# function Revoke-MemberTrust([string]$dir) { }
