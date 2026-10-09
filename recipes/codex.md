# Codex CLI (`codex`)

Tested with 0.161.0 on Windows 11, 2026-10-09. All conformance tests passed on the first try.

| Need | How |
|---|---|
| Version | `codex --version` |
| One-shot, prompt on stdin | `codex exec ... -` |
| Unattended, full permissions | `--dangerously-bypass-approvals-and-sandbox`; add `--skip-git-repo-check` to work outside git folders |
| JSON output | `--json`: one event per line; session in `thread.started.thread_id`, answer in `item.completed` where `item.type` is `agent_message`, failures in `turn.failed` or `error` |
| Continue a session | `codex exec resume [flags] <id> -` |
| Model | `-m <name>` |
| Working folder | `-C <folder>` for new sessions; `exec resume` has no `-C`, so set the process's working folder |
| Trust | not needed with `--skip-git-repo-check` |
| Unknown session | exit code 1, "no rollout found for thread id" |

Quirks:
- On Windows its sandbox (`-s read-only` / `workspace-write`) can fail to start any command ("setup refresh had errors"). The bypass flag above avoids the sandbox.
- Without `--json`, the final answer alone goes to stdout, but the session id is only on stderr.
