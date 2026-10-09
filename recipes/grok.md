# Grok Build (`grok`)

Tested with 1.0.50 on Windows 11, 2026-10-09. Conformance passed after the two fixes below.

| Need | How |
|---|---|
| Version | `grok --version` |
| One-shot, prompt on stdin | `-p -` (put it last) |
| Unattended, full permissions | `--permission-mode bypassPermissions` |
| JSON output | `--output-format streaming-messages-json`: one event per line; session in `session_id` (init and result events), content blocks in `assistant` events, failure in the `result` event (`is_error`, `stop_reason`) |
| Continue a session | `-r <id>` |
| Model | `-m <id>` |
| Working folder | the current folder (`--cwd` also exists) |
| Trust | not needed in `-p` mode |
| Unknown session | exit code 1, "Session ... not found locally" |

Quirks:
- `--output-format json` joins every text block, so progress notes such as "I'll look this up" end up in the answer. With the streaming format, keep only the text blocks after the last tool step.
- Any denied tool call cancels the whole run (`stop_reason: cancelled`) with an empty answer, so limits must come from bypassing approvals, not from denials. `--disallowed-tools` did not remove its terminal tool in this version; `--tools <list>` does limit it.
- A prompt passed as an argument from Windows PowerShell loses its double quotes; stdin keeps them.
- It may refuse prompts that look like "repeat this exact phrase" tests.
- It also loads skills from `~/.claude/skills`, so skills linked there reach Grok too.
