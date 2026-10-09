# selftest.ps1: tests the runner against a fake member (tests/fake), with no agent account and no cost.
#
#   selftest.ps1 [-Shell powershell|pwsh]
#
# It covers the parts of the runner that can differ between Windows, macOS and Linux: starting programs,
# argument quoting, paths with spaces, text encoding, large input and output, parallel calls, and stopping
# a member and everything it started at the time limit. It uses its own temporary home folder, so it does
# not touch the real roster. About 2 minutes. Prints PASS or FAIL per test; exit code 0 means all passed.
# ASCII only (see runner/contract.md, rule 6).
param([string]$Shell = '')

$shellArg = $Shell
$runner = Join-Path (Split-Path -Parent $PSScriptRoot) (Join-Path 'runner' 'ask.ps1')
. $runner
[Console]::OutputEncoding = $Utf8
$OutputEncoding = $Utf8

if (-not $shellArg) { $shellArg = if (Test-OnWindows) { 'powershell' } else { 'pwsh' } }
$shellExe = Resolve-Exe $shellArg
$root = Join-Path ([IO.Path]::GetTempPath()) ('call-agents-selftest-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
$home_ = Join-Path $root 'home with spaces'
$work = Join-Path $root 'work folder'
New-Item -ItemType Directory -Force (Join-Path $home_ 'adapters'), $work | Out-Null
$script:failed = 0

# The fake members: "fake" can do everything, "fake-nomodel" says it cannot choose a model,
# and "fake-missing" points at a program that does not exist.
$fakeDir = Join-Path $PSScriptRoot 'fake'
$adapters = Join-Path $home_ 'adapters'
Copy-Item (Join-Path $fakeDir 'fake-cli.ps1') $adapters
$adapterText = [IO.File]::ReadAllText((Join-Path $fakeDir 'fake.ps1'), $Utf8)
[IO.File]::WriteAllText((Join-Path $adapters 'fake.ps1'), $adapterText, $Utf8)
[IO.File]::WriteAllText((Join-Path $adapters 'fake-nomodel.ps1'), $adapterText, $Utf8)
[IO.File]::WriteAllText((Join-Path $adapters 'fake-missing.ps1'), $adapterText.Replace('Exe = (Get-FakeShell)', "Exe = 'no-such-cli-xyz'"), $Utf8)
$roster = [ordered]@{ pluginPath = (Split-Path -Parent $PSScriptRoot); autoTrust = $false; members = @(
        [ordered]@{ name = 'fake'; enabled = $true; supports = @{ session = $true; model = $true } },
        [ordered]@{ name = 'fake-nomodel'; enabled = $true; supports = @{ session = $true; model = $false } },
        [ordered]@{ name = 'fake-missing'; enabled = $true; supports = @{ session = $true; model = $true } }
    )
}
[IO.File]::WriteAllText((Join-Path $home_ 'members.json'), (ConvertTo-Json -InputObject $roster -Depth 5), $Utf8)
$envVars = @{ CALL_AGENTS_HOME = $home_; CALL_AGENTS_FAKE_SHELL = $shellExe }

function Show-Result([string]$name, [bool]$ok, [string]$detail) {
    if (-not $ok) { $script:failed++ }
    $mark = if ($ok) { 'PASS' } else { 'FAIL' }
    $d = ("$detail" -replace '\s+', ' ').Trim()
    if ($d.Length -gt 150) { $d = $d.Substring(0, 150) + '...' }
    Write-Output "$mark  $name$(if ($d) { " - $d" })"
}

function New-Brief([string]$name, [string]$text) {
    $p = Join-Path $work $name
    [IO.File]::WriteAllText($p, $text, $Utf8)
    $p
}

# Runs the runner's command line as a caller would; returns its exit code, parsed results and duration.
function Invoke-Runner([string[]]$arguments, [hashtable]$extraEnv) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $e = @{}; foreach ($k in $envVars.Keys) { $e[$k] = $envVars[$k] }
    if ($extraEnv) { foreach ($k in $extraEnv.Keys) { $e[$k] = $extraEnv[$k] } }
    $h = Start-Captured $shellExe (@('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $runner) + $arguments) '' $e $work
    $run = Wait-Captured $h ((Get-Date).AddMinutes(5))
    $results = @()
    try { $results = @($run.Stdout | ConvertFrom-Json) } catch {}
    if ($results.Count -eq 1 -and $results[0] -is [array]) { $results = @($results[0]) }
    @{ Exit = $run.ExitCode; Results = $results; First = ($results | Select-Object -First 1); Seconds = $sw.Elapsed.TotalSeconds; Raw = "$($run.Stdout)$($run.Stderr)" }
}

function Get-Text($r) { if (-not $r) { return '(no result)' }; if ($r.error) { "error: $($r.error)" } else { $r.answer } }

try {
    $ver = & $shellExe -NoProfile -Command '$PSVersionTable.PSVersion.ToString()'
    Write-Output "Self-test: runner run by $shellArg $ver; system: $([Environment]::OSVersion.VersionString)"

    # 1. The brief arrives exactly: quotes, a tab, Chinese and an emoji, several lines.
    $text = "Line one`nSay `"hi`" and 'bye'`n`tafter a tab`n" + (-join [char[]](0x4ECA, 0x5929)) + ' ' + [char]::ConvertFromUtf32(0x1F31E) + "`nLast line"
    $o = Invoke-Runner @('-Member', 'fake', '-BriefFile', (New-Brief 'exact.md' $text))
    Show-Result 'brief arrives exactly' ($o.First.answer -ceq $text) (Get-Text $o.First)

    # 2. A large brief and a large answer (the fake echoes it), so neither pipe blocks.
    $big = 'a' * 300000
    $o = Invoke-Runner @('-Member', 'fake', '-BriefFile', (New-Brief 'big.md' $big))
    Show-Result 'large brief and answer (300,000 characters)' ($o.First.answer.Length -eq 300000) "$($o.First.answer.Length) characters back; $([int]$o.Seconds) s"

    # 3. Sessions: continue one, and an unknown one is reported.
    $o = Invoke-Runner @('-Member', 'fake', '-BriefFile', (New-Brief 's1.md' 'first prompt of the session'))
    $sid = $o.First.session
    $o2 = Invoke-Runner @('-Member', 'fake', '-BriefFile', (New-Brief 's2.md' '@recall'), '-Session', $sid)
    Show-Result 'continue a session' ($sid -and $o2.First.answer -eq 'first prompt of the session') (Get-Text $o2.First)
    $o3 = Invoke-Runner @('-Member', 'fake', '-BriefFile', (New-Brief 's3.md' 'hello'), '-Session', 'no-such-session')
    Show-Result 'unknown session reported' (($o3.Exit -ne 0) -and ($o3.First.error -match 'not found')) (Get-Text $o3.First)

    # 4. -Model and -Extra reach the CLI unchanged, including a value with a space and one with a quote.
    $o = Invoke-Runner @('-Member', 'fake', '-BriefFile', (New-Brief 'm.md' '@model'), '-Model', 'model-x1')
    Show-Result '-Model reaches the CLI' ($o.First.answer -eq 'model=model-x1') (Get-Text $o.First)
    $o = Invoke-Runner @('-Member', 'fake', '-BriefFile', (New-Brief 'a.md' '@args'), '-Extra', '--flag-a "two words" --flag-b')
    $got = @("$($o.First.answer)" -split "`n")
    Show-Result '-Extra reaches the CLI, spaces kept' (($got -join '|') -eq '--flag-a|two words|--flag-b') ($got -join ' | ')

    # 5. -Dir with spaces in the path.
    $dir = Join-Path $work 'project folder'
    New-Item -ItemType Directory -Force $dir | Out-Null
    $o = Invoke-Runner @('-Member', 'fake', '-BriefFile', (New-Brief 'cwd.md' '@cwd'), '-Dir', $dir)
    $want = (Resolve-Path -LiteralPath $dir).Path.TrimEnd('\', '/')
    $have = "$($o.First.answer)".TrimEnd('\', '/')
    $same = if (Test-OnWindows) { $have -eq $want } else { ($have -ceq $want) -or ($have -ceq "/private$want") -or ("/private$have" -ceq $want) }
    Show-Result '-Dir with spaces' $same "$have"

    # 6. The member flag reaches the member, and a member cannot call members.
    $o = Invoke-Runner @('-Member', 'fake', '-BriefFile', (New-Brief 'env.md' '@env CALL_AGENTS_MEMBER'))
    Show-Result 'member flag reaches the member' ($o.First.answer -eq '1') (Get-Text $o.First)
    $o = Invoke-Runner @('-Member', 'fake', '-BriefFile', (New-Brief 'g.md' 'hello')) @{ CALL_AGENTS_MEMBER = '1' }
    Show-Result 'member cannot call members' (($o.Exit -ne 0) -and ($o.First.error -match 'cannot call other members')) (Get-Text $o.First)

    # 7. Clear errors.
    $ok = New-Brief 'ok.md' 'hello'
    $o = Invoke-Runner @('-Member', 'fake-nomodel', '-BriefFile', $ok, '-Model', 'x')
    Show-Result 'model refused when unsupported' (($o.Exit -ne 0) -and ($o.First.error -match 'cannot choose a model')) (Get-Text $o.First)
    $o = Invoke-Runner @('-Member', 'nobody', '-BriefFile', $ok)
    Show-Result 'unknown member reported' (($o.Exit -ne 0) -and ($o.First.error -match 'not an enabled member')) (Get-Text $o.First)
    $o = Invoke-Runner @('-Member', 'fake', '-BriefFile', (Join-Path $work 'missing.md'))
    Show-Result 'missing brief reported' (($o.Exit -ne 0) -and [bool]$o.First.error) (Get-Text $o.First)
    $o = Invoke-Runner @('-Member', 'fake', '-BriefFile', (New-Brief 'empty.md' '   '))
    Show-Result 'empty brief reported' (($o.Exit -ne 0) -and ($o.First.error -match 'empty')) (Get-Text $o.First)
    $o = Invoke-Runner @('-Member', 'fake-missing', '-BriefFile', $ok)
    Show-Result 'CLI not installed reported' (($o.Exit -ne 0) -and ($o.First.error -match 'not installed')) (Get-Text $o.First)
    $o = Invoke-Runner @('-Member', 'fake', '-BriefFile', (New-Brief 'f.md' '@fail something broke'))
    Show-Result 'CLI failure passed on' (($o.Exit -ne 0) -and ($o.First.error -match 'something broke')) (Get-Text $o.First)

    # 8. A batch runs in parallel, keeps each answer with its call, and reports bad calls on their own.
    foreach ($n in 1..3) { New-Brief "p$n.md" "@sleep 6`n@env CALL_AGENTS_MEMBER" | Out-Null; New-Brief "q$n.md" "answer $n" | Out-Null }
    $calls = @(
        @{ member = 'fake'; briefFile = 'p1.md' }, @{ member = 'fake'; briefFile = 'p2.md' }, @{ member = 'fake'; briefFile = 'p3.md' },
        @{ member = 'fake'; briefFile = 'q2.md' }, @{ member = 'nobody'; briefFile = 'q1.md' }
    )
    $batch = Join-Path $work 'calls.json'
    [IO.File]::WriteAllText($batch, (ConvertTo-Json -InputObject $calls -Depth 3), $Utf8)
    $o = Invoke-Runner @('-Batch', $batch)
    $res = @($o.Results)
    Show-Result 'batch: one result per call, in order' (($res.Count -eq 5) -and ($res[3].answer -eq 'answer 2') -and ($res[4].error -match 'not an enabled')) "$($res.Count) results"
    Show-Result 'batch runs in parallel' ($o.Seconds -lt 16) ("{0:N0} s for three 6-second calls" -f $o.Seconds)

    # 9. The time limit stops the member and the process it started.
    $late = Join-Path $work 'late file.txt'
    $o = Invoke-Runner @('-Member', 'fake', '-BriefFile', (New-Brief 'slow.md' "@spawn-late 80 $late`n@sleep 300"), '-TimeoutMin', '1')
    Show-Result 'time limit stops the call' (($o.First.error -match 'Timed out') -and $o.Seconds -lt 90) ("{0:N0} s; {1}" -f $o.Seconds, (Get-Text $o.First))
    Start-Sleep -Seconds 35
    Show-Result 'nothing keeps running after the time limit' (-not (Test-Path -LiteralPath $late)) $(if (Test-Path -LiteralPath $late) { 'the late file was written' } else { 'the late file was never written' })
} catch {
    Show-Result 'self-test' $false $_.Exception.Message
} finally {
    Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
}

if ($script:failed) { exit 1 } else { exit 0 }
