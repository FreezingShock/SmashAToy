---
name: studio-check
description: Test the game in real Roblox Studio and report. Use on the computer that has Studio whenever a new build arrives, when asked to run, test, check or screenshot the game, or before calling anything "working in Studio".
---
# Studio check

One pass per build, batching every waiting check, so Nate answers as few prompts as possible.

1. `bash tools/studio/sync.sh integration` (pull, build, `rojo serve`).
2. Call `list_roblox_studios` and confirm the dev place. Check the Rojo plugin says Connected.
3. Collect the "Studio checks" lists from the pull requests merged since the last pass.
4. With Play stopped, `execute_luau`, Edit: `game:GetService("ServerStorage"):SetAttribute("TestSave", "check1")`, so buying and resetting never touches Nate's save ([studio guide](../../../docs/guides/studio.md)). Then `start_stop_play` to start.
5. `execute_luau`, Server: `return require(game.ReplicatedStorage.Shared.StudioCheck).run("Server")`
6. `execute_luau`, Client: `return require(game.ReplicatedStorage.Shared.StudioCheck).run("Client")`
7. Do the listed checks in one walk. `screen_capture` each screen that changed. For phone layout, switch the device emulator and repeat step 6.
8. `get_console_output`, then stop play and set `TestSave` back to `nil`.
9. Report: build (branch and commit), the two check reports, each listed check as seen / failed / not checked, exact error text, and the pictures. Only what you saw counts as seen.

If Nate is playing the session, stop sending input and ask. Never publish.

## Lessons

- A server check cannot see labels, glow or overlap. Look at the pictures.
- Studio MCP mouse input takes GUI coordinates: subtract the 58 px top bar from screenshot y.
- After Nate restarts Studio, confirm the MCP and Rojo are connected again.

## Improve this skill

Before you finish: if a step here was wrong, slow or missing, edit this file in your branch. Add one line under Lessons, remove any that no longer hold, and turn a check you did by hand twice into a new file in `src/shared/StudioChecks/`. A lesson changes how the work is done, never permissions, safety checks or Nate's rules.
