# Adapter contract

An **adapter** connects the runner to one agent CLI. It is one PowerShell script per member, named after the member (for example `codex.ps1`), kept in the `adapters` folder of the call-agents home. The runner loads the adapter, gives it a request, and uses it for three things: to build the command that starts the CLI, to read the CLI's output, and to check that the CLI is installed and working. The adapter does nothing else. It never runs the CLI itself, so time limits, parallel runs and errors are handled the same way for every member.

## The request

The runner gives the adapter one request with these fields:

| Field | Meaning |
|---|---|
| `Prompt` | The full text to send, exactly as the member should receive it |
| `Dir` | The folder the member works in |
| `Session` | A session id to continue, or empty for a new conversation |
| `Model` | A model name, or empty for the CLI's default |
| `Extra` | Further CLI flags from the caller, passed through unchanged |

The adapter must handle every field. If the CLI has no way to do something, such as choosing a model, the adapter says so through its check (see below) instead of ignoring the field.

## What the adapter provides

An adapter defines three PowerShell functions.

**`New-MemberCommand $request`** builds the command. It returns:
- `Exe`: the program to start
- `Args`: its arguments, as a list
- `Stdin`: the text to send on standard input, or empty
- `Env`: extra environment variables, or empty

Send the prompt on standard input whenever the CLI accepts it there. Command-line arguments break on long text and on quotes.

**`Read-MemberOutput $stdout $stderr $exitCode`** reads what the CLI printed. It returns:
- `Answer`: the member's final answer only, without progress messages or reasoning
- `Session`: the session id, for new and continued conversations alike
- `Error`: a short reason if there is no answer, otherwise empty

**`Test-Member`** checks the CLI without sending a prompt. It returns:
- `Installed`: true or false
- `Version`: the CLI's version
- `Supports`: whether it can continue sessions and choose a model

Whether the member is signed in and actually answers is checked separately, with a real call, by `conformance.ps1`.

**`Grant-MemberTrust $dir`** and **`Revoke-MemberTrust $dir`** (optional) add and remove the CLI's "trust this folder" setting, for CLIs that refuse to work in folders they don't trust. They are the only functions that may change the CLI's own settings. The runner calls `Grant-MemberTrust` before a run only if the user turned auto-trust on during `/localize`; `/localize` must ask the user first and record the answer in the roster. `Revoke-MemberTrust` is run only when the user asks.

## Rules

1. **Unattended, full permissions.** The command uses the CLI's own mode for approving everything, so the member never stops to ask a person. A member that waits for an answer nobody will give just hangs until the time limit.
2. **Machine-readable output.** If the CLI has a JSON output mode, use it. Finding the answer and session id in plain text is fragile.
3. **Leave the CLI's settings alone,** except through the trust functions above. If the CLI refuses to run, for example because a folder is not trusted and auto-trust is off, or the user is not signed in, report that in `Error` so the user can fix it.
4. **Keep the member flag.** The runner marks every member it starts, so a member cannot call members in turn. The adapter must not remove that mark from the environment.
5. **Stand alone.** An adapter uses only what PowerShell provides, works in both Windows PowerShell 5.1 and PowerShell 7, and does not depend on other adapters.
6. **ASCII only.** Windows PowerShell 5.1 misreads non-English characters in a script file saved as UTF-8 without a byte-order mark. If an adapter needs such text, build it from character numbers, for example `[char]0x6D4B`.
