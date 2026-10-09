# Adapter for the fake member used by tests/selftest.ps1. Contract: runner/contract.md.
# The "CLI" is fake-cli.ps1 next to this file, run by the PowerShell named in CALL_AGENTS_FAKE_SHELL
# (default: pwsh if installed, otherwise powershell).

function Get-FakeShell {
    if ($env:CALL_AGENTS_FAKE_SHELL) { return $env:CALL_AGENTS_FAKE_SHELL }
    if (Get-Command pwsh -CommandType Application -ErrorAction SilentlyContinue) { 'pwsh' } else { 'powershell' }
}

function New-MemberCommand($request) {
    $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $PSScriptRoot 'fake-cli.ps1'))
    if ($request.Session) { $a += "session:$($request.Session)" }
    if ($request.Model) { $a += "model:$($request.Model)" }
    $a += @($request.Extra)
    @{ Exe = (Get-FakeShell); Args = $a; Stdin = $request.Prompt; Env = @{ CALL_AGENTS_FAKE_STATE = (Join-Path $PSScriptRoot 'fake-state') } }
}

function Read-MemberOutput([string]$stdout, [string]$stderr, [int]$exitCode) {
    $answer = ''; $session = ''; $err = ''
    $j = $null
    try { $j = $stdout.Trim() | ConvertFrom-Json } catch {}
    if ($j) { $answer = "$($j.answer)"; $session = "$($j.session)" }
    if (-not $answer) { $err = ("No answer (exit code $exitCode). " + "$stderr".Trim()).Trim() }
    @{ Answer = $answer; Session = $session; Error = $err }
}

function Test-Member {
    $c = Get-Command (Get-FakeShell) -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    @{ Installed = [bool]$c; Version = 'fake 1.0'; Supports = @{ Session = $true; Model = $true } }
}
