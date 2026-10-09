# Claude Code (`claude`)

Tested with 2.1.294 on Windows 11, 2026-10-09. All conformance tests passed on the first try.

| Need | How |
|---|---|
| Version | `claude --version` |
| One-shot, prompt on stdin | `-p`, prompt piped in |
| Unattended, full permissions | `--dangerously-skip-permissions` |
| JSON output | `--output-format json`: one object; answer in `result`, session in `session_id`, failure in `is_error` |
| Continue a session | `--resume <id>` |
| Model | `--model <name>` |
| Working folder | the current folder |
| Trust | not needed in `-p` mode |
| Unknown session | exit code 1, "No conversation found with session ID" |

Quirks: none found. `--permission-mode dontAsk` combined with your own allow rules can still let it write files, so use the skip flag above for full permissions, not settings.
