# Film

Filming the real game for short vertical videos, and cutting them. Studio only: nothing here runs in a published game.

**Read:** [film guide](../guides/film.md).

**Check:** `lune run tests/film`, `lune run tests/film_claw`, `lune run tests/film_crew`, `python3 tools/film/check.py` (needs ffmpeg, Pillow, NumPy; not in CI), then `edit.py --still` on what you changed.

## Rules

- Film on the `film` test save only; the director refuses a real one.
- Show only what the game does. A number on screen comes from the take (`"to": "sale"`), and a card's line from the item's own text.
- Until launch: "coming soon", never "play now", and no prices or Robux.
- Words stay below y=150, above y=1450 and out of the right 140 pixels: the apps cover the rest.
- The British granny reads every video, and the captions are written the way she talks: short, sweet and gleeful about destruction.
- Voices are written descriptions of made-up characters. Never a recording or an imitation of a real person or a known character, and accents stay warm, not mocking.
- No password in the repo, a message or a log. `record.py` makes a new one for each run.
- The recorder puts back all it changes, also after an error. Keep new changes inside its `finally`.
- Only `win.py` calls Windows, so the rest can be checked anywhere.

## Lessons

- OBS shows the part of a window that hangs off the screen as white. The view has to fit on a screen, so a tall view needs a screen in portrait.
- Studio's log gets a `print` within seconds, not at once. Record the whole session and cut it by the log's own times; never start a recording on a log line.
- OBS's window capture has no picture for a moment after it is made or the window moves, and OBS answers "not ready" while it changes profile. Wait and ask again; never trust the first look.
- OBS in the tray ignores its window's close; `taskkill /PID` without `/F` closes it cleanly.
- Roblox's own buttons at the top left stay in every recording. The editor crops the top 60 of 1920 rows off each take.
- The magenta slate gives each take its exact zero. Log times only find the right slate.
- Hugging Face's normal download makes symbolic links, which Windows refuses without Developer Mode. Download with `local_dir` and load from that folder.
- The `autosmash` command does not swing the weapon. Film with `Weapons.hold`.
- Player code can't be stepped while a test waits: the mock runs the director by time, in 1/30 s steps.

## Gaps

- Nothing here has run in Studio or with OBS yet. The shots' cameras are set by numbers and need a look.
- One player is filmed. Several real players in one shot is not built.

## Files

| File | Job |
|---|---|
| `src/shared/FilmShots.luau` | The shots: player, toy, weapon, camera, what the player does |
| `src/shared/FilmPath.luau` | Camera paths as plain numbers |
| `src/server/Film.luau` | The director: sets up a shot, runs it, reports, retries |
| `src/client/Film.luau` | The slate, hidden menus, camera, playing the machines, marks |
| `tools/film/record.py`, `obs.py`, `win.py` | Recording on the Windows computer |
| `tools/film/takes.py` | Reading takes and finding moments in them |
| `tools/film/edit.py`, `draw.py`, `tools/film/fonts/` | The editor and everything it draws |
| `tools/film/voice.py`, `voices.json`, `voice_setup.ps1` | Reading the lines aloud with a local model |
| `tools/film/videos/` | One file per video |
| `tools/film/check.py`, `tests/film.luau`, `tests/film_claw.luau`, `tests/film_crew.luau` | Checks |
