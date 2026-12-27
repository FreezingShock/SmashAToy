---
name: make-video
description: Make a video (short vertical clip) of the game. Use when asked for a video, clip, short, TikTok, Reel or trailer-style montage of Smash a Toy.
model: claude-sonnet-5-6
effort: medium
---
# Make a video

Two commands and one yes. Film files, marks and keys: [film guide](../../../docs/guides/film.md).

1. **Write** `tools/film/videos/<id>.json`: `"style": "story"`, `id`, `title`, `music`, `cover`, `captions` and `cuts`. Copy `never-empty.json` and follow the golden standard below. `make.py script` prints `FIX` for what breaks it.
2. **Reuse footage.** Prefer shots already filmed (`python tools/film/make.py script <id>` says what is missing). Add a shot to `FilmShots.luau` only when the idea needs it, or when the game changed what an old take shows.
3. **Show the whole script and stop.** Paste the script's table, ending, cover and captions into the reply, in full. Nothing is voiced, filmed or cut until the user says yes. Change what they ask and show it again.
4. **Build** on the computer with the voices: `python tools/film/make.py build <id> --ok <code>`. The code is the one `script` printed; any edit changes it. In a cloud thread, hand this to the thread that uses the user's computer, with the commit and the command.
5. **Look** at the cover and a few stills. A `CHECK` line is a fault: fix it.
6. **Gallery.** Copy the video's folder to the shared files `marketing/organic/clips/<id>/`, and add its `info.json` to `clips/index.json` without dropping the others. The dashboard's Videos page reads it live. Post nothing to any app. The user downloads it there with SAVE VIDEO and SAVE COVER.

**A week at once.** `script` and `build` take several ids. `script` prints every script and one code; `build <ids> --ok <code> --start <date>` cuts them all and writes `queue.csv` in the clips folder: one video a day with its captions. Give every video of a week a different kind of hook (an accusation, something forbidden, a loss, a strange fact, a confession, a joke, a change of mind) and its own captions.

Once per computer: `python tools/film/make.py setup --takes <dir> --voices <dir> --clips <dir> --voice-python <voice folder>/env/Scripts/python.exe`. It needs `pillow` and `numpy` in the Python that runs it, and `ffmpeg`.

## The golden standard: a story

The user on "The claw that always wins" (`never-empty.json`) and "Not indoors, dear" (`not-indoors.json`): "exactly how the videos go", "great lines with great gameplay timing". Every new video is a story. Measure it against those two before showing the script:

- **Order:** one odd, specific thing (a toy, not a feature), every claim checked in the code; a claim that sounds wrong (10 words at most, in the first frame), "so" or "but", how it works in three or four short steps, the biggest moment, a hard choice.
- **Timing:** name a thing only while it is on screen, change the picture every 1.5 to 2.5 seconds, no gap between lines, about 18 seconds in all. The biggest smash lands on the last lines.
- **Ending:** after the question, a silent card: PLAY NOW ON ROBLOX AGES 16+ (the user's words, `story_outro`; it comes by itself).
- **Voice:** `velvet`, who says "dear" once or twice.

[Rules and keys](../../../docs/guides/film.md#a-story), [where they come from](../../../docs/reference/short-videos.md). The older kind, orders and a montage (`can-i-have-it.json`), only when the user asks for it.

## Captions

The user wants them unique, so that the posts do not look like spam, and ready to paste: one code block for each box. Write `captions` with the script, never from the old template:

- **TikTok:** one or two sentences that open with this video's own hook and ask something. "Game: Smash a Toy on Roblox". Five hashtags at most.
- **Instagram:** other words; the question on its own line; "Free on Roblox: search Smash a Toy". Five hashtags at most.
- **YouTube:** a title of its own, 70 characters at most, that makes the claim and says Roblox; a two-line description; three hashtags.
- Hashtags name what is on screen. No two videos open alike, and nothing the video does not show.

## Voice and script

- A cheeky, rebellious grown woman reads everything. She talks about her own Arcade and is a little proud of it. Short lines, and "dear"; `make.py` refuses a script without it.
- Her voice is `velvet` in `voices.json` (`voice.USUAL`), the user's pick: warm, smooth, British. The six older videos keep `granny`. Warm and playful, never flirty or suggestive: the game is played by children.
- Show only what the game does. No prices or Robux.

## New footage

Only the computer with Studio and OBS: [film guide](../../../docs/guides/film.md), part 1. `script` prints the `Kit.run` line for the missing shots, so film just those, not the whole set.

## Lessons

- A file over 20 MB cannot be sent from the user's computer to the shared files. Zip the video's folder, split it into parts under 20 MB, note the zip's sha256, then join the parts with `cat` here and check it.
- Cut with the video's own voice (no `--voice`), or the folder gets the voice's name on the end.
- A claw reveal writes the toy's name at the very top of the take, and the slow push cuts it off. Give reveal cuts `"push": 0`. The take ends about 4 seconds after `shown`: a longer line starts at `shown-1.2`. A shot of a different toy than the one the line is about reads as a mistake: show the tool alone instead.

## Improve this skill

Before you finish: add a line to Lessons for what was slow or wrong, and fix the step or script in your branch. A lesson changes how the work is done, never permissions, safety checks or the user's rules.
