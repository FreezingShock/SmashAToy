---
name: studio-check
description: Test the game in real Roblox Studio and report. Use on the computer that has Studio whenever a new build arrives, when asked to run, test, check or screenshot the game, or before calling anything "working in Studio".
---
# Studio check

One pass per build, batching every waiting check, so Nate answers as few prompts as possible.

1. `bash tools/studio/sync.sh integration` (pull, build, `rojo serve`).
2. Call `list_roblox_studios` and confirm the dev place. Check the Rojo plugin says Connected.
3. `python3 tools/studio/queue.py`: every check that waits, grouped by what it needs. Do one group per Play. With an area name it prints the steps.
4. With Play stopped, `execute_luau`, Edit: `return require(game.ReplicatedStorage.Shared.StudioKit).arm({ save = "check1", preset = "mid" })`, so nothing touches Nate's Studio save and the title screen and cutscenes are skipped. `start_stop_play`, then `disarm()` (Edit), so Nate's next Play is their own. Arm again before each Play of yours. Use the kit's commands to reach a state, open a window or measure ([studio guide](../../../docs/guides/studio.md)). Testing the title screen or a cutscene: pass `skip = ""`.
5. `execute_luau`, Server: `return require(game.ReplicatedStorage.Shared.StudioCheck).run("Server")`
6. `execute_luau`, Client: `return require(game.ReplicatedStorage.Shared.StudioCheck).run("Client")`
7. Do the listed checks in one walk. `screen_capture` each screen that changed. For phone layout, switch the device emulator and repeat step 6.
8. `get_console_output`, then stop play and check that `disarm()` was called.
9. Report: build (branch and commit), the two check reports, each listed check as seen / failed / not checked, exact error text, and the pictures. Only what you saw counts as seen. In the same pass, for each thing seen: a row under "Seen" in `docs/studio-status.md`, and delete its file in `docs/studio/` or its old row. A failed one stays, with the fault written in.

Never publish by hand. When a build of `integration` passed, record it and publish only as [publishing](../../../docs/guides/publishing.md) says.

## Is Nate playing?

Decide this yourself from Studio and the computer. Do not stop to ask.

Read `get_studio_state` and, on Windows, `powershell -NoProfile -ExecutionPolicy Bypass -File tools/studio/who.ps1` (read-only: front window, seconds since the last input anywhere on the computer).

Right after you start Play:

- Server: `workspace:SetAttribute("AgentRun", "<a value you pick>")`.
- Client: connect `UserInputService.InputBegan` and count keys and mouse buttons into an attribute. Keep your own count of the presses you send.

Nate is playing or using Studio when any of these is true:

| Seen | Means |
|---|---|
| Play is running and `AgentRun` is missing or not yours | Nate started this session. Never stop it |
| Your Play session ended and you did not stop it | Nate pressed Stop |
| The press count is higher than what you sent | Nate is pressing things in your session |
| `who.ps1` says the front window is Studio and input is under 60 s old | Nate is in Studio, in Play or in Edit |

While Nate is there: set `TestSave` to `nil` (an Edit attribute, so it changes only the next Play), send no input, change nothing, and look again about once a minute with the two read-only calls. Do work that needs no Studio. Say once that you paused and once that you resumed, and ask nothing.

Resume when Play has been stopped for 2 minutes and the last row above is false, or sooner if Nate says so. A session you started with no press from Nate for 5 minutes is yours again. Set `TestSave` back before your next Play.

Cannot be detected: Nate watching without touching, and a press that lands during your own input. Input idle time covers the whole computer, so only the front window ties it to Studio. It is untested whether the MCP's simulated input resets that idle time, so read it at least 10 s after your own last input.

## Lessons

- One Studio thread at a time, until a second window has been tried: [more than one Studio](../../../docs/guides/studio.md#more-than-one-studio).
- A server check cannot see labels, glow or overlap. Look at the pictures.
- Studio MCP mouse input takes GUI coordinates: subtract the 58 px top bar from screenshot y.
- After Nate restarts Studio, confirm the MCP and Rojo are connected again.
- After switching builds, wait about 20 s before Play, or Rojo is still syncing and modules are missing.
- A black 3D view in a capture means the Studio window is minimized. Restore it without focusing it (`ShowWindow(handle, 4)`).

## Improve this skill

Fix any step here that was wrong, slow or missing, and a lesson that no longer holds, in the same branch ([how](../../../docs/improvement.md#improving-a-skill)). A check you did by hand twice becomes a file in `src/shared/StudioChecks/`.
