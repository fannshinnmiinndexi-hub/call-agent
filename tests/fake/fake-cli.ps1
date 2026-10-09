# fake-cli.ps1: a pretend agent CLI, so the runner can be tested without any agent account.
# It reads the prompt on standard input and prints one JSON object: {"session": ..., "answer": ...}.
#
# Arguments (read raw from the command line, so PowerShell's own parsing cannot change them):
#   session:<id>   continue that session        model:<name>   the model to "use"
#   anything else  kept, and shown by @args
#
# Lines of the prompt that start with @ are commands. Without any, the answer is the prompt itself.
#   @recall          the first prompt of this session
#   @model           "model=<name>"
#   @args            the other arguments received, one per line
#   @cwd             the working folder
#   @env NAME        the value of an environment variable
#   @sleep N         wait N seconds
#   @spawn-late N F  start a separate process that writes the file F after N seconds
#   @fail MESSAGE    print MESSAGE on standard error and exit with code 1
#
# Sessions are kept in the folder named by CALL_AGENTS_FAKE_STATE. ASCII only (see runner/contract.md, rule 6).
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding $false

function Write-Bytes($stream, [string]$text) {
    $b = $utf8.GetBytes($text); $stream.Write($b, 0, $b.Length); $stream.Flush()
}

function Stop-Fake([string]$message) {
    Write-Bytes ([Console]::OpenStandardError()) $message
    exit 1
}

# The raw arguments: everything after this script's path on the command line.
$all = [Environment]::GetCommandLineArgs()
$me = [IO.Path]::GetFileName($PSCommandPath)
$start = 0
for ($i = 0; $i -lt $all.Count; $i++) { if ([IO.Path]::GetFileName($all[$i]) -eq $me) { $start = $i + 1; break } }
$session = ''; $model = ''; $rest = @()
for ($i = $start; $i -lt $all.Count; $i++) {
    $a = $all[$i]
    if ($a.StartsWith('session:')) { $session = $a.Substring(8) }
    elseif ($a.StartsWith('model:')) { $model = $a.Substring(6) }
    else { $rest += $a }
}

# The prompt, read as UTF-8 bytes so the console's own encoding settings don't matter.
$ms = New-Object System.IO.MemoryStream
[Console]::OpenStandardInput().CopyTo($ms)
$prompt = $utf8.GetString($ms.ToArray())

$state = $env:CALL_AGENTS_FAKE_STATE
if (-not $state) { $state = Join-Path ([IO.Path]::GetTempPath()) 'call-agents-fake' }
New-Item -ItemType Directory -Force $state | Out-Null
if ($session) {
    $file = Join-Path $state "$session.txt"
    if (-not (Test-Path -LiteralPath $file)) { Stop-Fake "error: session $session not found" }
} else {
    $session = [guid]::NewGuid().ToString()
    $file = Join-Path $state "$session.txt"
    [IO.File]::WriteAllText($file, $prompt, $utf8)
}

$out = @(); $hasCommand = $false
foreach ($line in ($prompt -split "\r?\n")) {
    if (-not $line.StartsWith('@')) { continue }
    $hasCommand = $true
    $p = $line.Substring(1).Split([char[]]@(' '), 3)
    switch ($p[0]) {
        'recall' { $out += [IO.File]::ReadAllText($file, $utf8) }
        'model' { $out += "model=$model" }
        'args' { $out += $rest }
        'cwd' { $out += (Get-Location).Path }
        'env' { $out += [Environment]::GetEnvironmentVariable($p[1]) }
        'sleep' { Start-Sleep -Seconds ([int]$p[1]) }
        'spawn-late' {
            $shell = (Get-Process -Id $PID).Path
            $cmd = "Start-Sleep -Seconds $([int]$p[1]); Set-Content -LiteralPath '$($p[2])' -Value late"
            if ($PSVersionTable.PSEdition -eq 'Desktop' -or $IsWindows) {
                Start-Process -FilePath $shell -ArgumentList @('-NoProfile', '-Command', $cmd) -WindowStyle Hidden | Out-Null
            } else {
                Start-Process -FilePath $shell -ArgumentList @('-NoProfile', '-Command', $cmd) | Out-Null
            }
        }
        'fail' { Stop-Fake "error: $($line.Substring(6))" }
    }
}
$answer = if ($hasCommand) { $out -join "`n" } else { $prompt }
Write-Bytes ([Console]::OpenStandardOutput()) (ConvertTo-Json -Compress -InputObject ([ordered]@{ session = $session; answer = $answer }))
exit 0
