# Making a video

The game plays its own shots, OBS records them, and a script cuts them. To make a video from a finished file, `tools/film/make.py` runs parts 2 and 3 (skill `make-video`). Rules and files: [film card](../areas/film.md).

## 1. Record (the computer with Studio)

Once: `python -m venv <film>/env`, then `<film>/env/Scripts/python -m pip install pillow numpy`; use that Python for the scripts below. Close Studio's side panels.

1. Close OBS. `bash tools/studio/sync.sh integration`, open the dev place.
2. Before Play, in the edit view: `Kit.arm({ save = "film", skip = "menu" })`. Press Play.
3. In a terminal, left running: `python tools/film/record.py --takes <folder>`. It turns the second screen's picture to portrait and moves Studio there. With `--wide` it touches no screen and crops the middle; that is softer.
4. At `READY`, on the Server: `Kit.run({{"film", "calibrate"}})`. The magenta screen shows where the game's view is.
5. At `ROLLING`: `Kit.run({{"film", "first"}})`. A set (`videos` has every shot the videos use, about 15 minutes; `first`, `smash`, `machines`, `test`), `{ "S1", "C1" }`, or `{ shots = "smash", takes = 2, from = "S4" }`.
6. It ends by itself after `[Film] done`, puts everything back and lists the takes. `{"film", "stop"}` ends the shots early.

`python tools/film/record.py --try-screen` turns the second screen for 5 seconds and back, and does nothing else.

### The game page's video

Roblox shows one 16:9 video first on the game's page: mp4, 60 seconds and 100 MB at most, 3 uploads a month, and a refused one counts. No voice, no ads or claims ("free", "best", "out now"), few words, only what the live game has. The user uploads it, once the build it shows is live.

1. Record with `record.py --takes <folder> --landscape` (no screen is turned) and `Kit.run({{"film", "page"}})`: 22 shots, in one Play session because S12 smashes the toy C7 won.
2. `python tools/film/edit.py tools/film/videos/game-page.json --takes <folder> --out <page folder>`. It uses wide takes only; `"draft": true` lets it use tall ones, for a rough cut.

`"wanted"` in the file lists words the user asked for although they read as an ad ("PLAY NOW"). Roblox's page allows words that describe the game and nothing that promotes it, so also make `--wordless-end`: the same video with only the logo at the end, to upload if the first is refused.

Its captions are blocks like the logo (`tools/film/blocks.py`), capitals only: `*words*` take the colors of the cut's `look` (`roll`, `smash`, `sell`, `build`, `green`, `star`), the rest are white; `block` is a block's size in pixels (15; 22 for the opening lines), `|` breaks the line.

Look at a camera before anybody records it: `lune run tools/film/preview /tmp/pv B1:0.2,5,12`, then `node tools/ui-preview/trail.mjs /tmp/pv 0,1,2`.

## 2. Voices (the computer with an NVIDIA card)

Once, about 15 GB: `powershell -ExecutionPolicy Bypass -File tools/film/voice_setup.ps1 <voice folder>`. It has its own Python and models, so deleting the folder removes it.

```
<voice folder>\env\Scripts\python.exe tools/film/voice.py --out <voices> --audition --voice all    every voice reads three lines
<voice folder>\env\Scripts\python.exe tools/film/voice.py --out <voices>        every line of every video, in the usual voice
```

It writes `<voices>/<video>/<voice>/<line>.mp3`. A voice is a description in `tools/film/voices.json`; to change one, delete `<voices>/cast/<voice>.wav` and run it with `--again`. Lines are the hook, each `say` and the outro; `read`, `hook_read` and the outro's `read` say it differently from the caption. Don't run it while filming: both want the graphics card.

## 3. Cut

```
python tools/film/edit.py tools/film/videos/how-big.json --takes <folder> --still 0 1 3 6     a sheet of moments
python tools/film/edit.py tools/film/videos/how-big.json --takes <folder> --out <clips>       the video
python tools/film/edit.py --takes <folder> --voices <voices> --out <clips>                       every video
python tools/film/takes.py <folder> <small>     half-size copies, to plan cuts on another computer
```

Add `--voices <voices>`: the lines are read aloud in the video's own voice (`velvet`, unless its file names another) (`--voice island` picks another, `--voice none` is silent). With a voice, a cut waits for its line, the words appear as they are said, and a voice other than the video's own is added to the video's id.

`<clips>/<id>/` gets `video.mp4` (1080x1920, 60 fps), `preview.mp4`, `cover.jpg`, a text file for each app and `info.json`; `<clips>/index.json` lists every video. A line that starts with `CHECK` is a fault to fix: a black frame, a magenta one, a wrong length or loudness.

## A video's file

`id`, `title`, `hook`, `music` (a song in `art/music`), `cuts`, and `captions` (`tiktok`, `instagram`, `youtube` with `title` and `description`), its own for each app. `"title_for": 1` holds the logo large over the first second, and the headline follows it. `outro` and `cover` come from `tools/film/defaults.json` unless written. `cover.at` is the second its picture is taken from; with `"cut": 8` it counts from that cut, which a story needs because its voice sets the times. The older videos have `line` in place of `captions`. `"draft": true` marks one that is not for posting. In text, `*word*` is lit, `|` breaks the line and `{icon}` draws an icon from `IconSheet`.

A cut:

| Key | Does |
|---|---|
| `shot` or `take` | What to show; the newest take of a shot. `film` with `films` uses any video file |
| `from` | `"hit-0.4"`, `"hit3"`, `"big-1"` (the mark worth most), `"last"`, `"phase=carry+0.5"`, or seconds |
| `len`, `speed` | Seconds, rounded to the song's half beat; 0.5 is slow motion |
| `in` | `cut`, `flash`, `punch` or `whip` |
| `zoom`, `x`, `y`, `push` | Tighter crop, its middle, slow push |
| `say`, `say_at`, `read` | A caption, word by word; `read` is said instead of it |
| `title`, `card`, `steps`, `counter`, `ribbon` | Logo, item card, checklist, climbing coins, promo strip |
| `point` | A drawn ring or arrow at `x`, `y` (shares of the frame), with `text` |
| `sfx`, `sound`, `hush` | More game sounds, the take's own volume, no sound for the drawings |

Every hit in a take gives the picture a small kick. For a `film`, list them in `kicks`.

## A story

`"style": "story"` makes a video that explains one thing, and the voice sets its pace. [Why it looks like this](../reference/short-videos.md). Every new video is one; `never-empty.json` and `not-indoors.json` are the models.

- No `hook`: the first line is the hook, and starts on the first frame. The voice ends on the question. Then a silent card says PLAY NOW ON ROBLOX AGES 16+ under the logo for 2 seconds, the last cut still moving behind it (`"live"`) (`story_outro` in `defaults.json`, the user's words); `"outro": null` leaves it out.
- A line lasts as long as the voice needs. `len` only shares that time among the line's pictures, and `hold` adds seconds after it. Cuts do not wait for the song's beat.
- `"more": true` on the next cut goes on with the same line over a new picture.
- Captions show one whole phrase at a time (up to six words), low in the picture, in step with the voice.
- `plate` puts one or two big words on top, for a number or a name. `grey` takes the color out from that second of the cut on.

`make.py script` prints a `FIX` line when the first line is over 10 words, the whole is not 15 to 110 words (with a voice), one picture would stand for over 3.2 seconds, it does not end on a question, or a caption is missing, asks nothing or has too many hashtags. `--voice none` gives a silent draft whose length is only a guess.

- `headline` (in the video's file) stays up from the first frame to the card, in place of the corner logo. `"outro": "follow_outro"` is the card that also asks for a like and follow, spoken.

## A new shot

A hit for a short video is one line: `hit("an anvil on Toaster Pup", toy, "anvil", 4)`. It turns on two keys any pad shot can use:

- `calm`: only the toy, its pad and a dark floor stay while the shot runs. Walls, machines, signs, damage numbers, snow, light shafts and sky are gone, also what the Arcade builds or loads meanwhile. Only the filming player's screen changes, and only in Studio on a test save.
- `fits = 0.62`: the toy fills that share of the picture's height, whatever its size. The path is then written in toys: `eye` is a direction (length 1 is the distance worked out), `look = { 0, 0.5, 0 }` the toy's middle.

See the framing first: `lune run tools/film/preview /tmp/pv H1:0.5 --tall`. A shot takes about a minute; run several side by side.

Add it to `FilmShots.List`, run `lune run tests/film`, record it with the `test` set first. Marks come from the game: `start`, `hit`, `finish`, `launch`, `win`, `sale`, `frenzy`, `bought`, `rebirth`, `below`, `phase`, `shown`, `end`.
