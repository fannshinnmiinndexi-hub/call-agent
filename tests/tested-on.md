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

## Not tested yet

- macOS and Linux. PowerShell 7 now passes on Windows, so the remaining risk is in the parts that differ by system: stopping a process tree, paths, and each CLI's behaviour there.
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
