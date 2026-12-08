# Tested on

One row per test run. Add a row whenever the plugin is tested on a new system, with a new caller or with a new member CLI. Leave out session ids and personal paths.

| Date | System | PowerShell | Caller | Members (CLI version) | What ran | Result |
|---|---|---|---|---|---|---|
| 2026-10-09 | Windows 11 Pro | 5.1 | Claude Code 2.1.294 | claude 2.1.294, codex 0.161.0, grok 1.0.50, dsh 0.2.0-rc.2 | `/localize` (setup), `conformance.ps1` for all four | All 8 tests pass for all four, after two test fixes for Grok (see below) |
| 2026-10-09 | Windows 11 Pro | 5.1 | Claude Code 2.1.294 | grok, codex, deepseek | `/call-agents`: one batch of three in parallel, then a follow-up in Grok's session | Correct answers, checked by hand and against the source; follow-up remembered the first answer |
| 2026-10-09 | Windows 11 Pro | 5.1 | Grok 1.0.50 | claude, codex, grok, dsh | `/localize check` | All four pass; two unclear steps in the skill, since fixed |
| 2026-10-10 | Windows 11 Pro | 5.1 and 7.6.6 | Claude Code 2.1.294 | codex (dsh for the no-model check) | `tests/runner-tests.ps1` | All 13 pass in both: Chinese and emoji round trip, `-Dir`, `-Extra`, `-Model`, error messages, the member guard, a batch with failing calls, the same member twice in parallel, and the time limit stopping the member and everything it started |
| 2026-10-10 | Windows 11 Pro | 7.6.6 | Claude Code 2.1.294 | claude, codex, grok, dsh | `conformance.ps1` for all four | All 8 pass for all four |
| 2026-10-10 | Windows 11 Pro | 5.1 | Codex 0.161.0 | none | `/localize check` | Stopped before testing, correctly: Codex's own instructions forbid the home folder, and the skill says to stay within your own limits |
| 2026-10-10 | Windows 11 Pro | 5.1 and 7.6.6 | Claude Code 2.1.294 | the fake member (`tests/fake`) | `tests/selftest.ps1` | All 19 pass in both: exact brief round trip (quotes, tab, Chinese, emoji), 300,000-character brief and answer, sessions, `-Model`, `-Extra` with spaces, `-Dir` with spaces, member flag and guard, six error cases, batch order and parallelism, and the time limit stopping a process the member started. A control run confirmed that process does write its file when not stopped |
| 2026-12-08 | GitHub Actions: Windows Server 2025, Ubuntu 26.04, macOS 26 (arm64) | 5.1 and 7.6.10 on Windows; 7.6.10 on Linux and macOS | the workflow | the fake member (`tests/fake`) | `tests/selftest.ps1` through `.github/workflows/selftest.yml`, on the first push to GitHub | All 19 pass on each system and in each PowerShell |

## Test scripts

- `selftest.ps1`: the runner against a fake member. No accounts, no cost, about 2 minutes. Run it first on any new system.
- `runner-tests.ps1`: the runner's options with a real member (default `codex`). About 10 short calls.
- `../runner/conformance.ps1 -Member <name>`: one real member's adapter against the contract.
- `../.github/workflows/selftest.yml`: runs `selftest.ps1` on Windows, Linux and macOS when the plugin is pushed to GitHub.

## Not tested yet

- Real agent CLIs on macOS and Linux. The self-test passes there (2026-12-08), which covers what differs by system in the runner: starting and stopping processes, paths, quoting, encoding. Each agent CLI's own behaviour on those systems still needs `/localize` there.
- Codex as a caller doing real work: it needs its own instructions to allow the home folder first.
- Gemini or any other agent as a member or caller.

## Fixes that came out of testing

- Grok's adapter returned its progress notes with the answer; it now reads only the text after the last tool step.
- Grok refuses "repeat this exact phrase" prompts, so the conformance tests ask ordinary questions instead.
- The environment test rejected a correct `NAME=1` answer; it now accepts it.
- The "members can't call members" guard could be bypassed through `conformance.ps1`; it is now checked on every call.
- `/localize` failed to find the plugin through linked skill folders, and `/localize check` didn't name its command; both are clarified in the skill.
- Codex's errors kept only the last lines of its message, which can be usage text; the adapter now keeps the lines that start with "error".
- A test script with Chinese text failed only under Windows PowerShell 5.1, which misreads UTF-8 script files without a byte-order mark. Scripts are now ASCII-only, and the contract says so (rule 6).
