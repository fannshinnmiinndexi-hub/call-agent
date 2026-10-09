# call-agents

Version 0.2.1 (2026-10-10). Tested on Windows only, with Windows PowerShell 5.1 and PowerShell 7; see `tests/tested-on.md`.

**call-agents** lets one AI agent call other AI agents installed on the same computer, such as Claude, Codex, Gemini or Grok, as if they were its own subagents. The caller writes a brief, a member runs it in its own CLI with its own model and tools, and the answer comes back to the caller to check. Use it when a different model is the point: an independent second solve, a source only one agent can reach, or a strength the caller lacks. The plugin works with any agent as caller and any set of members. It ships no fixed list of agents; `/localize` finds the CLIs installed on a computer and sets each one up.

**The runner** (`runner/`) sends a brief to a member and returns the member's answer and session id. A member runs unattended with full permissions, as if the user had started it. One call can send the same brief, or different briefs, to several members at once; they run in parallel, and the runner returns every answer when all have finished or the time limit is reached. To continue a conversation, the caller passes the session id back. The runner keeps no records: each CLI saves its own sessions in its home folder.

**Adapters** connect the runner to each CLI. An adapter is a small script that translates the runner's options into one CLI's flags and reads its output. The runner itself knows nothing about any particular CLI.

**Two skills** sit on top. `/localize` sets up a computer: it finds the installed CLIs, writes and tests an adapter for each one, and lists the members that pass in a roster. Adapters and the roster are kept in a folder outside any project: `.call-agents` in the user's home folder (for example `C:\Users\<name>\.call-agents`). To use another folder, set the environment variable `CALL_AGENTS_HOME` to its path. `/call-agents` is the workflow a caller follows: choose one or more members, write the brief, run it, continue the session if needed, and check the answer.

## Requirements

- **PowerShell.** Windows PowerShell 5.1 comes with Windows. On macOS and Linux, install PowerShell 7 (`pwsh`) first. So far the plugin has only been tested on Windows, where both versions pass.
- **Callers that can run commands and read and write files.** An agent without a shell cannot use the plugin.
- **A capable agent for `/localize`.** Setting up a member means probing a CLI and writing and debugging its adapter. Any caller can use `/call-agents` afterwards.

## Install

Keep this folder in one place, then make the two skills visible to each agent that will act as a caller: link or copy `skills/call-agents` and `skills/localize` into that agent's skills folder, or tell the agent in its instructions where the two `SKILL.md` files are. The skills find the runner through this folder, so don't move it after installing. Finally, ask any caller to run `/localize`. Run it again whenever you install, update or remove an agent CLI.

To check the runner on a new computer before setting up any agent, run `tests/selftest.ps1`. It uses a fake member, so it needs no accounts and costs nothing.
