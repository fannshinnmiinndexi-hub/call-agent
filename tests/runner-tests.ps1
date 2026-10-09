# runner-tests.ps1: end-to-end tests of the runner's options, through its command line as a caller uses it.
#
#   runner-tests.ps1 [-Member codex] [-NoModelMember deepseek] [-Shell powershell|pwsh]
#
# Needs a roster made by /localize. -Member should be a cheap, reliable member that can run shell commands.
# -NoModelMember is a member whose roster entry says it cannot choose a model (skipped if empty).
# -Shell picks the PowerShell that runs the runner, so the same tests cover Windows PowerShell 5.1 and PowerShell 7.
# About 10 short calls and 3 minutes. Prints PASS or FAIL per test; exit code 0 means all passed.
# This file is kept ASCII-only: non-English text is built from character numbers, because Windows PowerShell 5.1
# misreads UTF-8 scripts that have no byte-order mark. (Backslash-u escapes are not safe either: editors and
# tools may turn them into the real characters.)
param(
    [string]$Member = 'codex',
    [string]$NoModelMember = 'deepseek',
    [string]$Shell = 'powershell'
)

# ask.ps1 has parameters of the same names, so keep ours before loading its functions.
$target = $Member; $noModel = $NoModelMember; $shellName = $Shell
$runner = Join-Path (Split-Path -Parent $PSScriptRoot) 'runner\ask.ps1'
. $runner
[Console]::OutputEncoding = $Utf8
$OutputEncoding = $Utf8

$shellExe = Resolve-Exe $shellName
$work = Join-Path ([IO.Path]::GetTempPath()) ('call-agents-tests-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Force $work | Out-Null
$script:failed = 0

function Show-Result([string]$name, [bool]$ok, [string]$detail) {
    if (-not $ok) { $script:failed++ }
    $mark = if ($ok) { 'PASS' } else { 'FAIL' }
    $d = ("$detail" -replace '\s+', ' ').Trim()
    if ($d.Length -gt 170) { $d = $d.Substring(0, 170) + '...' }
    Write-Output "$mark  $name$(if ($d) { " - $d" })"
}

function New-Brief([string]$name, [string]$text) {
    $p = Join-Path $work $name
    [IO.File]::WriteAllText($p, $text, $Utf8)
    $p
}

# Runs the runner's command line and returns its exit code, its parsed results and how long it took.
function Invoke-Runner([string[]]$arguments, [hashtable]$envVars, [int]$waitMin = 25) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $a = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $runner) + $arguments
    $h = Start-Captured $shellExe $a '' $envVars $work
    $run = Wait-Captured $h ((Get-Date).AddMinutes($waitMin))
    $results = @()
    try { $results = @($run.Stdout | ConvertFrom-Json) } catch {}
    if ($results.Count -eq 1 -and $results[0] -is [array]) { $results = @($results[0]) }
    @{ Exit = $run.ExitCode; Results = $results; Seconds = [int]$sw.Elapsed.TotalSeconds; Raw = "$($run.Stdout)$($run.Stderr)" }
}

function Get-Text($r) { if ($r.error) { "error: $($r.error)" } else { $r.answer } }

try {
    Write-Output "Runner tests: member $target, shell $shellName ($shellExe)"

    # 1. Non-English text survives the round trip: Chinese and an emoji in the brief, and in the answer.
    $zh = -join [char[]](0x4ECA, 0x5929, 0x5929, 0x6C14, 0x5F88, 0x597D)   # "the weather is nice today"
    $word = -join [char[]](0x6D4B, 0x8BD5)                                 # "test"
    $sun = [char]::ConvertFromUtf32(0x1F31E)                               # sun emoji
    $brief = New-Brief 'zh.md' ("Translate this Chinese sentence into English: $zh $sun`n" +
        "On a second line, write the Chinese word $word, followed by the emoji from the sentence.")
    $o = Invoke-Runner @('-Member', $target, '-BriefFile', $brief)
    $r = $o.Results | Select-Object -First 1
    $okEn = [bool]($r.answer -match 'weather'); $okZh = [bool]("$($r.answer)".Contains($word)); $okSun = [bool]("$($r.answer)".Contains($sun))
    Show-Result 'non-English text round trip' ($okEn -and $okZh -and $okSun) "english=$okEn chinese=$okZh emoji=$okSun; $(Get-Text $r)"

    # 2. -Dir: the member works in the given folder.
    $dir = Join-Path $work 'project'
    New-Item -ItemType Directory -Force $dir | Out-Null
    $token = 'dir-' + (Get-Random -Maximum 99999)
    [IO.File]::WriteAllText((Join-Path $dir 'note.txt'), "The token is $token.", $Utf8)
    $brief = New-Brief 'dir.md' 'Read the file note.txt in your current folder and reply with the token it contains, nothing else.'
    $o = Invoke-Runner @('-Member', $target, '-BriefFile', $brief, '-Dir', $dir)
    $r = $o.Results | Select-Object -First 1
    Show-Result '-Dir sets the working folder' ($r.answer -like "*$token*") (Get-Text $r)

    # 3. -Extra reaches the CLI: an unknown flag must make the CLI fail and name the flag.
    $brief = New-Brief 'ok.md' 'Reply OK.'
    $o = Invoke-Runner @('-Member', $target, '-BriefFile', $brief, '-Extra', '--no-such-flag-xyz')
    $r = $o.Results | Select-Object -First 1
    Show-Result '-Extra passes flags to the CLI' (($o.Exit -ne 0) -and ($r.error -match 'no-such-flag-xyz')) (Get-Text $r)

    # 4. -Model reaches the CLI: an unknown model name must give an error, not an answer.
    $o = Invoke-Runner @('-Member', $target, '-BriefFile', $brief, '-Model', 'no-such-model-xyz')
    $r = $o.Results | Select-Object -First 1
    Show-Result '-Model passes the model to the CLI' (($o.Exit -ne 0) -and [bool]$r.error) (Get-Text $r)

    # 5. A member that cannot choose a model is refused before anything runs.
    if ($noModel) {
        $o = Invoke-Runner @('-Member', $noModel, '-BriefFile', $brief, '-Model', 'any-model')
        $r = $o.Results | Select-Object -First 1
        Show-Result '-Model refused for a member without model choice' (($o.Exit -ne 0) -and ($r.error -match 'cannot choose a model') -and $o.Seconds -lt 30) (Get-Text $r)
    }

    # 6. Errors that need no call: unknown member, missing brief, and the member flag.
    $o = Invoke-Runner @('-Member', 'no-such-member', '-BriefFile', $brief)
    Show-Result 'unknown member reported' (($o.Exit -ne 0) -and (($o.Results | Select-Object -First 1).error -match 'not an enabled member')) (Get-Text ($o.Results | Select-Object -First 1))
    $o = Invoke-Runner @('-Member', $target, '-BriefFile', (Join-Path $work 'missing.md'))
    Show-Result 'missing brief file reported' (($o.Exit -ne 0) -and [bool](($o.Results | Select-Object -First 1).error)) (Get-Text ($o.Results | Select-Object -First 1))
    $o = Invoke-Runner @('-Member', $target, '-BriefFile', $brief) @{ CALL_AGENTS_MEMBER = '1' }
    Show-Result 'member cannot call members' (($o.Exit -ne 0) -and (($o.Results | Select-Object -First 1).error -match 'cannot call other members')) (Get-Text ($o.Results | Select-Object -First 1))

    # 7. A batch with one good call, two bad ones, and the same member twice in parallel.
    $a1 = 'ALPHA-' + (Get-Random -Maximum 99999); $b1 = 'BETA-' + (Get-Random -Maximum 99999)
    New-Brief 'alpha.md' "Reply with the word $a1 and nothing else." | Out-Null
    New-Brief 'beta.md' "Reply with the word $b1 and nothing else." | Out-Null
    $calls = @(
        @{ member = $target; briefFile = 'alpha.md' },
        @{ member = $target; briefFile = 'beta.md' },
        @{ member = 'no-such-member'; briefFile = 'alpha.md' },
        @{ member = $target; briefFile = 'missing.md' }
    )
    $batch = Join-Path $work 'calls.json'
    [IO.File]::WriteAllText($batch, (ConvertTo-Json -InputObject $calls -Depth 3), $Utf8)
    $o = Invoke-Runner @('-Batch', $batch)
    $res = @($o.Results)
    $ra = $res | Where-Object { $_.answer -like "*$a1*" } | Select-Object -First 1
    $rb = $res | Where-Object { $_.answer -like "*$b1*" } | Select-Object -First 1
    Show-Result 'batch returns one result per call' ($res.Count -eq 4) "$($res.Count) results, exit code $($o.Exit)"
    Show-Result 'same member twice in parallel' ($ra -and $rb -and $ra.session -and $rb.session -and ($ra.session -ne $rb.session) -and -not ($ra.answer -like "*$b1*")) "$($ra.answer) / $($rb.answer)"
    Show-Result 'bad calls fail alone' ((@($res | Where-Object { $_.error }).Count -eq 2) -and ($o.Exit -ne 0)) ((@($res | Where-Object { $_.error }) | ForEach-Object { $_.error }) -join ' | ')

    # 8. The time limit stops the member and everything it started.
    $late = Join-Path $work 'late.txt'
    $brief = New-Brief 'slow.md' ("Run this as one shell command, without changing it, then reply DONE:`n" +
        "powershell -NoProfile -Command `"Start-Sleep -Seconds 100; Set-Content -Path '$late' -Value late`"")
    $o = Invoke-Runner @('-Member', $target, '-BriefFile', $brief, '-TimeoutMin', '1')
    $r = $o.Results | Select-Object -First 1
    Show-Result 'time limit stops the call' (($r.error -match 'Timed out') -and $o.Seconds -lt 110) "$($o.Seconds) s; $(Get-Text $r)"
    Start-Sleep -Seconds 60
    Show-Result 'nothing keeps running after the time limit' (-not (Test-Path -LiteralPath $late)) $(if (Test-Path -LiteralPath $late) { 'late.txt was written after the stop' } else { 'late.txt never written' })
} catch {
    Show-Result 'runner tests' $false $_.Exception.Message
} finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}

if ($script:failed) { exit 1 } else { exit 0 }
