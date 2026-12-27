# Film

Filming the real game for short vertical videos, and cutting them. Studio only: nothing here runs in a published game.

**Read:** [film guide](../guides/film.md). **Making a video:** skill `make-video`. **Posting one:** skill `post-video`. **What makes short videos work:** [short-videos](../reference/short-videos.md).

**Check:** `lune run tests/film`, `lune run tests/film_claw`, `lune run tests/film_crew`, `python3 tools/film/check.py` (needs ffmpeg, Pillow, NumPy; not in CI), then `edit.py --still` on what you changed.

## Rules

- Film on the `film` test save only; the director refuses a real one.
- Show only what the game does. A number on screen comes from the take (`"to": "sale"`), and a card's line from the item's own text.
- New videos end on a card: PLAY NOW ON ROBLOX AGES 16+ (the user). No prices or Robux.
- The game page's video (`videos/game-page.json`) is the exception to the voice and the endings: 16:9, music and short captions only, because Roblox refuses voices, claims and ads there. `edit.py` checks it.
- The user sees the whole script and says yes before anything is voiced, filmed or cut (`make.py` asks for its code).
- Words stay below y=150, above y=1450 and out of the right 140 pixels: the apps cover the rest.
- A cheeky, rebellious grown woman reads every new video, in the `velvet` voice (the six older ones keep the British granny): she talks about her Arcade and says "dear". Playful, never flirty or suggestive. Captions are written the way she talks.
- Voices are written descriptions of made-up characters. Never a recording or an imitation of a real person or a known character, and accents stay warm, not mocking.
- No password in the repo, a message or a log. `record.py` makes a new one for each run.
- The recorder puts back all it changes, also after an error. Keep new changes inside its `finally`.
- Only `win.py` calls Windows, so the rest can be checked anywhere.

- The golden standard is a story: `never-empty.json` and `not-indoors.json` in `tools/film/videos/` (the user: "exactly how the videos go"). What to copy is in the `make-video` skill.
- Each video has its own captions for each app (the user). Two never open alike.

## Lessons

- To study a public video, draw its frames on one canvas inside its page (the user's browser) and take a screenshot. A call ends after 45 seconds.

- OBS shows the part of a window that hangs off the screen as white. The view has to fit on a screen, so a tall view needs a screen in portrait.
- Studio's log gets a `print` within seconds, not at once. Record the whole session and cut it by the log's own times; never start a recording on a log line.
- OBS's window capture has no picture for a moment after it is made or the window moves, and OBS answers "not ready" while it changes profile. Wait and ask again; never trust the first look.
- OBS in the tray ignores its window's close; `taskkill /PID` without `/F` works.
- Roblox's own buttons at the top left stay in every recording. The editor crops the top 60 of 1920 rows off each take.
- Hired workers finish a toy in about 5 seconds, before the player swings. A shot sends them home unless it says `crew`; then `does` puts the toy down when the camera rolls.
- `rebirths` and `run` of a filmed player have to pass `Prestige.goal`, or R2 has no `rebirth` mark (the goal went up once). `tests/film.luau` checks it now.
- Look at the marks before the picture: a weapon shot without a `launch` was still recharging (the nuke needs 25 s), and a `finish` before the first `hit` was not the player.
- A camera ends up 1.35 to 2 times as far out as its numbers. Keep it within 42 studs of the pad's middle, or it films the inside of a stand.
- The user found the first wide cut too zoomed in and its captions too small: `FilmShots.BackWide` and the size of a caption's blocks are set for that. Check captions at a phone's width, 390 pixels.
- The room changes under the cameras: winter put candy canes at the pad's corners and snowflakes over it. Run `tools/film/preview` on the shots before a night of filming.
- `Prompts.update` turns the prompts back on every frame; only `Prompts.setHidden` keeps them away.
- A new player's Arcade is empty now. A state that needs a machine says so in `built`.
- Studio records only its own sound, but low (about -33 dB): the page video lifts each cut with `"sound": 2.2`. Silence at the start of a take proves that no music of the user's got in.
- What the claw rolls is luck. Look at the prize before cutting a story on it: the page video's roll was a Common toy, so its reveal comes from the Toy Cannon's take.
- A full crew bursts any ordinary toy in one hit, so nobody sees them work. `crewOf` in `FilmShots` hires four at level 5 with middling weapons. Film them in their own zones: round the pad they are too small, and the parts bury them.
- The user wants everything shown to be named: each rarity in its own color (`legendary` to `singularity` in `blocks.py`), each weapon by its name in the game, each machine.
- Plan cuts from the half-size copies (`takes.py`); the finals come from the PC and fall on the same moments.
- The magenta slate gives each take its exact zero. Log times only find the right slate.
- Hugging Face's normal download makes symbolic links, which Windows refuses without Developer Mode. Download with `local_dir` and load from that folder.
- The `autosmash` command does not swing the weapon. Film with `Weapons.hold`.
- Player code can't be stepped while a test waits: the mock runs the director by time, in 1/30 s steps.

- A story about one toy needs `prize`: the smash shot takes what the claw shot won, so both are filmed in one Play session, claw first.

## Gaps

- Not filmed yet: F1, F2, M2, B2, C10, D1 to D4, K1 to K5, S13, W5, W6. Wide: B1, C7 to C9, E1, S11, S12, T1 to T5, U1, W1, W3, W4.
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
| `tools/film/blocks.py` | The block captions of wide videos |
| `tools/film/preview.luau` | Draws what a shot's camera shows, without Studio |
| `tools/film/voice.py`, `voices.json`, `voice_setup.ps1` | Reading the lines aloud with a local model |
| `tools/film/make.py`, `defaults.json` | Script for approval, then voice and cut; the ending and captions every video shares |
| `tools/film/post.py` | Posts on TikTok, Instagram and YouTube |
| `tools/film/make.py`, `defaults.json` | Script for approval, then voice and cut; what videos share |
| `tools/film/videos/` | One file per video |
| `tools/film/check.py`, `tests/film.luau`, `tests/film_claw.luau`, `tests/film_crew.luau` | Checks |
