# Tested on

One row per test run. Add a row whenever the plugin is tested on a new system, with a new caller or with a new member CLI. Leave out session ids and personal paths.

| Date | System | PowerShell | Caller | Members (CLI version) | What ran | Result |
|---|---|---|---|---|---|---|
| 2026-10-09 | Windows 11 Pro | 5.1 | Claude Code 2.1.294 | claude 2.1.294, codex 0.161.0, grok 1.0.50, dsh 0.2.0-rc.2 | `/localize` (setup), `conformance.ps1` for all four | All 8 tests pass for all four, after two test fixes for Grok (see below) |
| 2026-10-09 | Windows 11 Pro | 5.1 | Claude Code 2.1.294 | grok, codex, deepseek | `/call-agents`: one batch of three in parallel, then a follow-up in Grok's session | Correct answers, checked by hand and against the source; follow-up remembered the first answer |
| 2026-10-09 | Windows 11 Pro | 5.1 | Grok 1.0.50 | claude, codex, grok, dsh | `/localize check` | All four pass; two unclear steps in the skill, since fixed |

## Not tested yet

- macOS and Linux, and PowerShell 7 on any system.
- Runner options `-Model`, `-Extra` and `-Dir`; the time limit stopping a member; a batch in which one call fails.
- Codex, Gemini or another agent as the caller.

## Fixes that came out of testing

- Grok's adapter returned its progress notes with the answer; it now reads only the text after the last tool step.
- Grok refuses "repeat this exact phrase" prompts, so the conformance tests ask ordinary questions instead.
- The environment test rejected a correct `NAME=1` answer; it now accepts it.
- The "members can't call members" guard could be bypassed through `conformance.ps1`; it is now checked on every call.
- `/localize` failed to find the plugin through linked skill folders, and `/localize check` didn't name its command; both are clarified in the skill.
