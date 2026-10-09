---
name: localize
description: Set up call-agents on this computer. Finds the agent CLIs installed here, writes and tests an adapter for each, and records the members that pass in a roster. Use when call-agents is first installed, when an agent CLI is installed, updated or removed, or when a member stops working.
---

# Localize

`/localize` turns the call-agents framework into a working setup for this computer. The runner can only call members that have a tested adapter and an entry in the roster; this skill makes both. Run it once after installing, and again whenever the agent CLIs on this computer change. It talks to the user at two points, before it changes anything and when it finishes; everything in between it does on its own.

## Before you start

1. **Find the plugin folder.** It is two levels above this skill (the folder that holds `runner/`). If this skill's folder is a link, follow the link first: the plugin is two levels above the link's target. If this skill was copied elsewhere, read `pluginPath` from an existing roster, or ask the user.
2. **Find the home folder.** Use the path in the environment variable `CALL_AGENTS_HOME` if it is set; otherwise `.call-agents` in the user's home folder. Create it, with an `adapters` folder inside, if it does not exist.
3. **Check your own limits.** If your own instructions forbid you to write in the home folder, or to change other tools' settings, tell the user now: suggest a home folder you may use, and treat auto-trust as unavailable.
4. **Look for agent CLIs.** Check which known agent CLIs are on the PATH (the `recipes/` folder lists the ones the plugin knows) and note their versions. Do not run any of them yet.
5. **Ask the user, in one message:**
   - which of the CLIs found should become members, and whether any others should be added;
   - whether to turn on auto-trust: explain that some CLIs refuse to work in a folder until it is marked as trusted, and that auto-trust lets the runner mark folders in those CLIs' settings by itself before each run;
   - for each new member (one with no entry in the roster yet): what it is good at and what the user wants to use it for. If the user is unsure, offer to search online for each agent's known strengths, if you can search.

   Wait for the answer before going on.

## Set up each member

Do these steps for each CLI the user chose. Members are independent, so one that fails does not stop the others.

1. **Start from the recipe.** If `recipes/` has a note for this CLI, read it first: it records flags and quirks found on another computer. Treat it as a lead, not a fact, because the CLI may have changed since.
2. **Probe the CLI.** Work through `references/cli-probe-checklist.md`: read the CLI's help, then confirm each point with small test calls in a scratch folder, `probe/` inside the home folder. Keep test prompts tiny; every call uses the user's account.
3. **Write the adapter.** Copy `runner/_template.ps1` to `adapters/<member>.ps1` in the home folder and fill it in, following `runner/contract.md`. The member's name is the CLI's usual name in lower case, such as `codex`.
4. **Test it.** Run `runner/conformance.ps1 -Member <member>`. If a test fails, fix the adapter and run it again. After three failed rounds, stop: the member is not enabled, and the reason goes in the roster.
5. **Clean up.** Delete the `probe/` folder.

## Write the roster

Write `members.json` in the home folder. Keep entries for members that were not set up this time, unless their CLI is gone.

```json
{
  "pluginPath": "E:/tools/call-agents",
  "autoTrust": false,
  "updated": "2026-10-09",
  "members": [
    {
      "name": "codex",
      "enabled": true,
      "version": "0.161.0",
      "supports": { "session": true, "model": true },
      "strengths": "Running code: calculations, data, simulations",
      "weaker": "Current events; long explanatory prose",
      "knownIssues": [],
      "tested": "2026-10-09"
    }
  ]
}
```

- `strengths` and `weaker` are what callers read to choose a member, so make them short and concrete. For a new member, write them from the user's answer, or from your online search if the user asked for one. When you update an existing entry, keep its `strengths` and `weaker` text as it is; the user may have edited it.
- `version` is the text `Test-Member` reports, exactly as it reports it.
- A member that failed its tests has `"enabled": false` and the reason in `knownIssues`.
- `knownIssues` also records any workaround the adapter uses, so the next `/localize` knows why the adapter looks the way it does.

## Finish

Tell the user, briefly:
- which members are ready, and which are not and why;
- anything the user must do themselves, such as signing in to a CLI or trusting a folder;
- any change made to the plugin itself, and why;
- where the roster is, and that they can edit each member's `strengths` and `weaker` text there.

## Run again

- `/localize` with no arguments repeats the whole setup. Members that still pass keep their adapters.
- `/localize <member>` sets up only that member again, for example after its CLI was updated.
- `/localize check` changes nothing: for every enabled member in the roster, run `runner/conformance.ps1 -Member <member>` (its first test is `Test-Member`), and report which still pass. The members can be tested in parallel. If a member's reported version differs from the roster's `version`, say so; the CLI was probably updated.

## Rules

- **Don't install or sign in.** Never install, update or remove a CLI, and never sign in or enter a password or key for the user. If a CLI needs that, tell the user in the final report.
- **Change CLI settings only through trust.** Use only an adapter's trust functions, and only if the user turned auto-trust on.
- **Tweak the plugin only to make it fit this computer.** Adapters, the roster and other local files go in the home folder. You may change the plugin itself (the runner, the tests, the skills, the recipes) when this computer needs it, for example when a test is wrong for a CLI here or the runner fails on this system. Keep each change as small as possible, and make it work for other computers too where you can. Don't change `runner/contract.md` in a way that breaks existing adapters. Record every change in `plugin-changes.md` in the home folder (date, file, what and why), so it can be redone after the plugin is updated, and list the changes in the final report. If a change would help every computer, such as a bug fix, say so in the report, so the user can have it added to the shared plugin. When a recipe turns out to be out of date, update it and note the CLI version and date you tested.
- **Stay within your own limits.** Never use a member, a script or the runner to do something your own instructions don't allow you to do.
