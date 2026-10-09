# CLI probe checklist

For each item, read the CLI's help first, then confirm with a tiny test call in `probe/`. Write down the answer; the adapter is built from these notes.

1. **Version.** Which command prints the version?
2. **One-shot mode.** Which flag runs a single prompt and exits by itself, without opening an interactive screen?
3. **Prompt on standard input.** Can the prompt be sent on standard input? Test a prompt with several lines and double quotes, and ask the CLI to repeat it back exactly.
4. **Unattended, full permissions.** Which flag approves everything? Test: ask it to create a file in `probe/`. It must do so without stopping to ask.
5. **Working folder.** Does it work in the current folder, or does it need a flag?
6. **Output.** Is there a JSON output mode? Where in the output are the final answer and the session id? Make sure progress messages and reasoning can be left out of the answer.
7. **Continuing a session.** Which flag continues a session by id? Test: tell it a code word, then continue the session and ask for the word back.
8. **Model.** Which flag chooses the model? Test one model name.
9. **Trust.** Does it refuse to work in a folder it doesn't trust? If so, where is that setting stored, and how is a folder added or removed?
10. **Failures.** What do the output and exit code look like when a session id doesn't exist? Test with a made-up id. For a CLI that isn't signed in, use the help or docs; never sign out to test it.
11. **Member flag.** Does the environment reach the commands it runs? Test: set a variable, ask it to print it.
