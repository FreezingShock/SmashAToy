---
name: make-video
description: Make a video (short vertical clip) of the game. Use when asked for a video, clip, short, TikTok, Reel or trailer-style montage of Smash a Toy.
model: claude-sonnet-5-6
effort: medium
---
# Make a video

Two commands and one yes. Film files, marks and keys: [film guide](../../../docs/guides/film.md).

1. **Write** `tools/film/videos/<id>.json`: `id`, `title`, `music`, `hook`, `hook_read`, `line` (the video's own caption sentence, with emojis) and `cuts`. Copy `can-i-have-it.json`. The ending, captions, hashtags and cover come from `tools/film/defaults.json`; do not write them out.
2. **Reuse footage.** Prefer shots already filmed (`python tools/film/make.py script <id>` says what is missing). Add a shot to `FilmShots.luau` only when the idea needs it, or when the game changed what an old take shows.
3. **Show the whole script and stop.** Paste the script's table, ending, cover and captions into the reply, in full. Nothing is voiced, filmed or cut until the user says yes. Change what they ask and show it again.
4. **Build** on the computer with the voices: `python tools/film/make.py build <id> --ok <code>`. The code is the one `script` printed; any edit changes it. In a cloud thread, hand this to the thread that uses the user's computer, with the commit and the command.
5. **Look** at the cover and a few stills. A `CHECK` line is a fault: fix it.
6. **Gallery.** Copy the video's folder to the shared files `marketing/organic/clips/<id>/`, and add its `info.json` to `clips/index.json` without dropping the others. The dashboard's Videos page reads it live. Post nothing to any app. The user downloads it there with SAVE VIDEO and SAVE COVER.

**A week at once.** `script` and `build` take several ids. `script` prints every script and one code; `build <ids> --ok <code> --start <date>` cuts them all and writes `queue.csv` in the clips folder: one video a day with its captions. The `tour-*` files are the first batch, where the voice describes what is on screen.

Once per computer: `python tools/film/make.py setup --takes <dir> --voices <dir> --clips <dir> --voice-python <voice folder>/env/Scripts/python.exe`. It needs `pillow` and `numpy` in the Python that runs it, and `ffmpeg`.

## Two kinds

- **Orders** (`can-i-have-it.json`): she bosses the player around, a montage of the loop. The golden standard below.
- **Story** (`"style": "story"`, `never-empty.json`): she explains one thing. For ads and posts about one feature. Write it in this order: a claim that sounds wrong (10 words at most), "so" or "but", how it works in three or four short steps, the biggest moment, a question with two sides. Name a thing only while it is on screen, change the picture every 1.5 to 2.5 seconds, and check every claim against the game's code. [Rules and keys](../../../docs/guides/film.md#a-story), [where they come from](../../../docs/reference/short-videos.md). `make.py script` prints `FIX` for what breaks them.

## The golden standard

The user called "Get it for me, dear" (`tools/film/videos/can-i-have-it.json`, velvet voice) the golden standard. Copy its shape and measure every new video against it before showing the script:

- **Voice and character:** `velvet`; the grown woman who bosses the player and says "dear".
- **Script:** the hook is her first order, on screen whole from the first frame. Short orders, the screen obeys each one: win, smash, sell, then bigger each time, ending on the nuke.
- **Pacing:** 8 cuts of about 1.6 to 2.5 seconds, a new one for every line, 21 seconds in all with the ending.
- **Captions:** her words, word by word, with the one that matters in `*yellow*`.
- **Cover:** a few words from her biggest order, the logo, "out now!".
- **Post text:** "SMASH A TOY - OUT NOW!", one cheeky `line` with emojis, the shared hashtags.

## Voice and script

- A cheeky, rebellious grown woman reads everything. She bosses the player around ("Get toys at the claw machine for me, dear!", "Smash it now!", "Can you sell it for me?") and the screen does it, in the game's loop: win, smash, sell. Each ask is bigger, up to one last huge smash. Short lines. She keeps asking, and keeps saying "dear"; `make.py` refuses a script without it.
- Her voice is `velvet` in `voices.json` (`voice.USUAL`), the user's pick: warm, smooth, British. The six older videos keep `granny`. Warm and playful, never flirty or suggestive: the game is played by children.
- The hook is what makes someone wait for the next line.
- Show only what the game does. No prices or Robux.
- The game is out: the ending says so.

## New footage

Only the computer with Studio and OBS: [film guide](../../../docs/guides/film.md), part 1. `script` prints the `Kit.run` line for the missing shots, so film just those, not the whole set.

## Lessons

- Instagram and TikTok allow 5 hashtags; YouTube ignores all of them above 60.
- A file over 20 MB cannot be sent from the user's computer to the shared files. Zip the video's folder, split it into parts under 20 MB, note the zip's sha256, then join the parts with `cat` here and check it.
- Cut with the video's own voice (no `--voice`), or the folder gets the voice's name on the end.
- A claw reveal writes the toy's name at the very top of the take, and the slow push cuts it off. Give reveal cuts `"push": 0`.

## Improve this skill

Before you finish: add a line to Lessons for what was slow or wrong, and fix the step or script in your branch. A lesson changes how the work is done, never permissions, safety checks or the user's rules.
