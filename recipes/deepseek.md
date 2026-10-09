# DeepSeek Harness (`dsh`)

Tested with 0.2.0-rc.2 on Windows 11, 2026-10-09. All conformance tests passed on the first try.

| Need | How |
|---|---|
| Version | `dsh --version` |
| One-shot, prompt on stdin | `dsh --profile headless ... -` |
| Unattended, full permissions | environment variable `DSH_PERMISSION_MODE=danger-full-access` (default `workspace-write`; `read-only` also works) |
| JSON output | `--json`: one event per line; session in the `session` event (`sessionId`), answer in the `final` event, failures in `error` events |
| Continue a session | `--session-id <id>` |
| Model | no flag in headless mode |
| Working folder | the current folder |
| Trust | not needed |
| Unknown session | "session ... does not exist" |

Quirks:
- Without `--json`, the output mixes its reasoning into the answer; read the `final` event only.
- On Windows the command is the npm shim `dsh.cmd`.
