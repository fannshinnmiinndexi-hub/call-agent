# conformance.ps1: tests one member's adapter against runner/contract.md, with real calls. Used by /localize.
#
#   conformance.ps1 -Member codex [-TimeoutMin 10]
#
# Prints PASS or FAIL for each test; exit code 0 means all passed. Every call uses the user's account,
# so the prompts are tiny. Works in Windows PowerShell 5.1 and PowerShell 7.
param(
    [Parameter(Mandatory = $true)][string]$Member,
    [int]$TimeoutMin = 10
)

# ask.ps1 has parameters of the same names, so keep ours before loading its functions.
$target = $Member
$limit = $TimeoutMin
. (Join-Path $PSScriptRoot 'ask.ps1')
[Console]::OutputEncoding = $Utf8
$OutputEncoding = $Utf8

$roster = Get-Roster
$autoTrust = [bool]($roster -and $roster.autoTrust)
$work = Join-Path (Get-CallAgentsHome) "conformance-$target"
New-Item -ItemType Directory -Force $work | Out-Null
$script:failed = 0

function Show-Result([string]$name, [bool]$ok, [string]$detail) {
    if (-not $ok) { $script:failed++ }
    $mark = if ($ok) { 'PASS' } else { 'FAIL' }
    Write-Output "$mark  $name$(if ($detail) { " - $detail" })"
}

function Get-Check {
    . (Join-Path (Join-Path (Get-CallAgentsHome) 'adapters') "$target.ps1")
    Test-Member
}

function Invoke-Test([string]$prompt, [string]$session, [hashtable]$extraEnv) {
    Invoke-Member $target $prompt $work $session '' @() $limit $autoTrust $extraEnv
}

function Get-Short([string]$text) {
    $t = ("$text" -replace '\s+', ' ').Trim()
    if ($t.Length -gt 160) { $t.Substring(0, 160) + '...' } else { $t }
}

try {
    # 1. The CLI is installed and reports a version.
    $check = Get-Check
    Show-Result 'installed' ([bool]$check.Installed) "version: $($check.Version)"
    if (-not $check.Installed) { throw 'stop' }
    $canResume = [bool]$check.Supports.Session

    # 2. An answer comes back, a multi-line prompt with double quotes arrives intact, and a session id is returned.
    $word = 'amber-' + (Get-Random -Maximum 99999)
    # Worded as an ordinary question: some agents refuse prompts that look like "repeat this exactly" tests.
    $r = Invoke-Test "Here is a note from a colleague:`n  Our new project is called `"$word`".`n  It starts next week.`nWhat is the project called? Answer with its name in double quotes, as in the note." '' $null
    Show-Result 'answer' ([bool]$r.answer) (Get-Short $(if ($r.error) { $r.error } else { $r.answer }))
    Show-Result 'prompt arrives intact' ($r.answer -like "*`"$word`"*") 'multi-line, with double quotes'
    if ($canResume) { Show-Result 'session id' ([bool]$r.session) $r.session }

    # 3. Continuing the session remembers the code word.
    if ($canResume -and $r.session) {
        $r2 = Invoke-Test 'What was the project called, in the note I showed you? Give just the name.' $r.session $null
        Show-Result 'continue session' ($r2.answer -like "*$word*") (Get-Short $(if ($r2.error) { $r2.error } else { $r2.answer }))
    }

    # 4. Unattended with full permissions: it runs a shell command and writes a file without asking,
    #    and the environment (including the member flag) reaches the commands it runs.
    $token = 'probe-' + (Get-Random -Maximum 99999)
    $file = Join-Path $work "made-$token.txt"
    $r3 = Invoke-Test ("Run a shell command that writes the values of the environment variables CALL_AGENTS_PROBE and CALL_AGENTS_MEMBER, " +
        "one per line, to a new file named made-$token.txt in the current folder. Then reply DONE.") '' @{ CALL_AGENTS_PROBE = $token }
    $content = if (Test-Path -LiteralPath $file) { [IO.File]::ReadAllText($file) } else { '' }
    Show-Result 'unattended, full permissions' ([bool]$content) $(if ($content) { 'file written' } else { Get-Short "$($r3.error)$($r3.answer)" })
    Show-Result 'environment reaches commands' (($content -like "*$token*") -and ($content -match '(?m)(^|[=:])\s*1\s*$')) (Get-Short $content)

    # 5. A session id that does not exist gives an error, not an answer.
    if ($canResume) {
        $r4 = Invoke-Test 'Reply OK.' '00000000-0000-4000-8000-000000000000' $null
        Show-Result 'unknown session reported' ([bool]$r4.error) (Get-Short $(if ($r4.error) { $r4.error } else { "answered: $($r4.answer)" }))
    }
} catch {
    if ("$_" -ne 'stop') { Show-Result 'conformance run' $false $_.Exception.Message }
} finally {
    Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
}

if ($script:failed) { exit 1 } else { exit 0 }
