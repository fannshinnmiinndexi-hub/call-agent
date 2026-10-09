# ask.ps1: the call-agents runner. See README.md, runner/contract.md and skills/call-agents/SKILL.md.
#
#   ask.ps1 -Member codex -BriefFile brief.md [-Dir <folder>] [-Session <id>] [-Model <name>] [-Extra "<flags>"] [-TimeoutMin 20]
#   ask.ps1 -Batch calls.json [-TimeoutMin 20]
#
# Prints a JSON array with one result per call: member, answer, session, error, seconds.
# Exit code 0 means every call returned an answer.
# Dot-sourced (. ask.ps1) it only defines its functions; conformance.ps1 uses it that way.
# Works in Windows PowerShell 5.1 and PowerShell 7.
param(
    [string]$Member,
    [string]$BriefFile,
    [string]$Dir,
    [string]$Session,
    [string]$Model,
    [string]$Extra,
    [int]$TimeoutMin = 20,
    [string]$Batch
)

$ErrorActionPreference = 'Stop'
$MemberFlag = 'CALL_AGENTS_MEMBER'
$Utf8 = New-Object System.Text.UTF8Encoding $false

function Get-CallAgentsHome {
    if ($env:CALL_AGENTS_HOME) { return $env:CALL_AGENTS_HOME }
    Join-Path ([Environment]::GetFolderPath('UserProfile')) '.call-agents'
}

function Get-Roster {
    $f = Join-Path (Get-CallAgentsHome) 'members.json'
    if (-not (Test-Path -LiteralPath $f)) { return $null }
    [IO.File]::ReadAllText($f, $Utf8) | ConvertFrom-Json
}

function Test-OnWindows { ($PSVersionTable.PSEdition -eq 'Desktop') -or $IsWindows }

# Splits a flag string such as '--a "b c" -d' into arguments, honouring double quotes.
function Split-Args([string]$text) {
    $list = @()
    foreach ($m in [regex]::Matches("$text", '(?:[^\s"]+|"[^"]*")+')) { $list += ($m.Value -replace '"', '') }
    return , $list
}

# Quotes one argument for a command line.
function Format-Arg([string]$a) {
    if ($a -eq '') { return '""' }
    if ($a -notmatch '[\s"]') { return $a }
    '"' + ($a -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"'
}

function Resolve-Exe([string]$exe) {
    if ([IO.Path]::IsPathRooted($exe)) { return $exe }
    $c = Get-Command $exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $c) { throw "'$exe' is not installed or not on the PATH." }
    $c.Source
}

function Stop-Tree($p) {
    try {
        if (Test-OnWindows) { & taskkill.exe /T /F /PID $p.Id 2>$null | Out-Null } else { $p.Kill($true) }
    } catch {}
}

# Starts a program with its output captured; returns a handle for Wait-Captured.
function Start-Captured([string]$exe, [string[]]$argList, [string]$stdin, [hashtable]$envVars, [string]$dir) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $exe
    $psi.Arguments = (@($argList) | ForEach-Object { Format-Arg $_ }) -join ' '
    $psi.WorkingDirectory = $dir
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = $Utf8
    $psi.StandardErrorEncoding = $Utf8
    if ($envVars) { foreach ($k in $envVars.Keys) { $psi.EnvironmentVariables[$k] = [string]$envVars[$k] } }
    $p = [System.Diagnostics.Process]::Start($psi)
    $h = @{ P = $p; Out = $p.StandardOutput.ReadToEndAsync(); Err = $p.StandardError.ReadToEndAsync() }
    try {
        # Written as bytes so the text arrives as UTF-8 in both PowerShell versions.
        if ($stdin) { $b = $Utf8.GetBytes($stdin); $p.StandardInput.BaseStream.Write($b, 0, $b.Length) }
        $p.StandardInput.Close()
    } catch {}
    $h
}

# Waits until the program ends or the deadline passes (then stops it and everything it started).
function Wait-Captured($h, [datetime]$deadline) {
    $ms = [int][Math]::Max(1000, ($deadline - (Get-Date)).TotalMilliseconds)
    $timedOut = -not $h.P.WaitForExit($ms)
    if ($timedOut) { Stop-Tree $h.P }
    $h.P.WaitForExit()
    @{ Stdout = $h.Out.Result; Stderr = $h.Err.Result; ExitCode = $h.P.ExitCode; TimedOut = $timedOut }
}

function Get-Tail([string]$text, [int]$lines = 10) {
    ((("$text".Trim()) -split "\r?\n") | Select-Object -Last $lines) -join "`n"
}

# Runs one call through the member's adapter and returns its result.
# The adapter is loaded inside this function, so each call gets a fresh copy.
function Invoke-Member([string]$member, [string]$prompt, [string]$dir, [string]$session, [string]$model,
    [string[]]$extra, [int]$timeoutMin, [bool]$autoTrust, [hashtable]$extraEnv) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $result = [ordered]@{ member = $member; answer = ''; session = ''; error = ''; seconds = 0 }
    try {
        # Checked here, not only in the main script, so conformance.ps1 and other callers of this function are covered.
        if ([Environment]::GetEnvironmentVariable($MemberFlag)) { throw 'This agent was started as a member and cannot call other members.' }
        $adapter =Join-Path (Join-Path (Get-CallAgentsHome) 'adapters') "$member.ps1"
        if (-not (Test-Path -LiteralPath $adapter)) { throw "No adapter for '$member'. Run /localize." }
        . $adapter
        if ($autoTrust -and (Get-Command Grant-MemberTrust -ErrorAction SilentlyContinue)) { Grant-MemberTrust $dir }
        $cmd = New-MemberCommand @{ Prompt = $prompt; Dir = $dir; Session = $session; Model = $model; Extra = @($extra | Where-Object { $_ }) }
        $envVars = @{}
        if ($cmd.Env) { foreach ($k in $cmd.Env.Keys) { $envVars[$k] = $cmd.Env[$k] } }
        if ($extraEnv) { foreach ($k in $extraEnv.Keys) { $envVars[$k] = $extraEnv[$k] } }
        $envVars[$MemberFlag] = '1'
        $h = Start-Captured (Resolve-Exe $cmd.Exe) @($cmd.Args) $cmd.Stdin $envVars $dir
        $run = Wait-Captured $h ((Get-Date).AddMinutes($timeoutMin))
        if ($run.TimedOut) { throw "Timed out after $timeoutMin minutes." }
        $out = Read-MemberOutput $run.Stdout $run.Stderr $run.ExitCode
        $result.answer = "$($out.Answer)".Trim()
        $result.session = "$($out.Session)"
        $result.error = "$($out.Error)".Trim()
        if (-not $result.answer -and -not $result.error) {
            $result.error = ("No answer (exit code $($run.ExitCode)).`n" + (Get-Tail $run.Stderr)).Trim()
        }
    } catch { $result.error = $_.Exception.Message }
    $result.seconds = [int]$sw.Elapsed.TotalSeconds
    [pscustomobject]$result
}

function Write-Results($results) {
    Write-Output (ConvertTo-Json -InputObject @($results) -Depth 4)
    $failed = @($results | Where-Object { -not $_.answer -or $_.error }).Count
    if ($failed) { exit 1 } else { exit 0 }
}

function New-ErrorResult([string]$member, [string]$message) {
    [pscustomobject][ordered]@{ member = $member; answer = ''; session = ''; error = $message; seconds = 0 }
}

if ($MyInvocation.InvocationName -eq '.') { return }

# ---------- Main ----------
[Console]::OutputEncoding = $Utf8
$OutputEncoding = $Utf8

if ([Environment]::GetEnvironmentVariable($MemberFlag)) {
    Write-Results (New-ErrorResult $Member 'This agent was started as a member and cannot call other members.')
}

# ----- Several members in parallel: each call runs in its own copy of this script -----
if ($Batch) {
    $batchPath = (Resolve-Path $Batch).Path
    $batchDir = Split-Path -Parent $batchPath
    $calls = [IO.File]::ReadAllText($batchPath, $Utf8) | ConvertFrom-Json
    $calls = @($calls)
    $shell = (Get-Process -Id $PID).Path
    $deadline = (Get-Date).AddMinutes($TimeoutMin + 2)
    $runs = @()
    foreach ($c in $calls) {
        $m = "$($c.member)"
        try {
            $brief = "$($c.briefFile)"
            if (-not (Test-Path -LiteralPath $brief) -and -not [IO.Path]::IsPathRooted($brief)) { $brief = Join-Path $batchDir $brief }
            if (-not (Test-Path -LiteralPath $brief)) { throw "Brief file not found: $($c.briefFile)" }
            $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $PSCommandPath, '-Member', $m,
                '-BriefFile', (Resolve-Path -LiteralPath $brief).Path, '-TimeoutMin', "$TimeoutMin")
            if ($c.dir) { $a += @('-Dir', "$($c.dir)") }
            if ($c.session) { $a += @('-Session', "$($c.session)") }
            if ($c.model) { $a += @('-Model', "$($c.model)") }
            if ($c.extra) { $a += @('-Extra', ((@($c.extra) | ForEach-Object { Format-Arg "$_" }) -join ' ')) }
            $runs += @{ Member = $m; H = (Start-Captured $shell $a '' $null (Get-Location).Path) }
        } catch { $runs += @{ Member = $m; Error = $_.Exception.Message } }
    }
    $results = foreach ($r in $runs) {
        if ($r.Error) { New-ErrorResult $r.Member $r.Error; continue }
        $run = Wait-Captured $r.H $deadline
        try { @($run.Stdout | ConvertFrom-Json)[0] }
        catch { New-ErrorResult $r.Member ("The call failed.`n" + (Get-Tail $run.Stderr)).Trim() }
    }
    Write-Results $results
}

# ----- One member -----
if (-not $Member) { Write-Results (New-ErrorResult '' 'Use -Member <name> -BriefFile <file>, or -Batch <calls.json>.') }
try {
    $roster = Get-Roster
    if (-not $roster) { throw 'No roster found. Run /localize first.' }
    $entry = @($roster.members | Where-Object { $_.name -eq $Member }) | Select-Object -First 1
    if (-not $entry -or -not $entry.enabled) { throw "'$Member' is not an enabled member. Run /localize, or pick another member." }
    if ($Session -and -not $entry.supports.session) { throw "'$Member' cannot continue sessions." }
    if ($Model -and -not $entry.supports.model) { throw "'$Member' cannot choose a model." }
    if (-not $BriefFile) { throw 'No brief. Use -BriefFile <file>.' }
    $prompt = [IO.File]::ReadAllText((Resolve-Path -LiteralPath $BriefFile).Path, $Utf8)
    if (-not $prompt.Trim()) { throw 'The brief file is empty.' }
    $workDir = if ($Dir) { (Resolve-Path -LiteralPath $Dir).Path } else { (Get-Location).Path }
} catch { Write-Results (New-ErrorResult $Member $_.Exception.Message) }

Write-Results (Invoke-Member $Member $prompt $workDir $Session $Model (Split-Args $Extra) $TimeoutMin ([bool]$roster.autoTrust) $null)
