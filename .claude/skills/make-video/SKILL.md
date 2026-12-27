---
name: make-video
description: Make a video (short vertical clip) of the game. Use when asked for a video, clip, short, TikTok, Reel or trailer-style montage of Smash a Toy.
model: claude-sonnet-5-6
---
# Make a video

First load `freezingnexus:showcase` with the Skill tool, when it is listed. Two commands and one yes. Film files, marks and keys: [film guide](../../../docs/guides/film.md).

1. **Write** `tools/film/videos/<id>.json`: `"style": "story"`, `id`, `title`, `headline`, `music`, `cover`, `captions`, `outro` and `cuts`. Copy a model and follow the standard below. `make.py script` prints `FIX` for what breaks it; clear those, and read each `WARN` (words over the wrong picture, a game word left unexplained, a stretch where [nothing happens](../../../docs/reference/short-videos.md#checked-by-the-tool)).
2. **Reuse footage.** Prefer shots already filmed (`python tools/film/make.py script <id>` says what is missing). Add a shot to `FilmShots.luau` only when the idea needs it, or when the game changed what an old take shows.
3. **Show the whole script and stop.** Paste the script's table, ending, cover and captions into the reply, in full. Nothing is voiced, filmed or cut until the user says yes. Change what they ask and show it again.
4. **Build** on the computer with the voices: `python tools/film/make.py build <id> --ok <code>`. The code is the one `script` printed; any edit changes it. In a cloud thread, hand this to the thread that uses the user's computer, with the commit and the command.
5. **Look** at the cover and a few stills. A `CHECK` line is a fault: fix it. A `WARN` about stillness: start that cut just before its hit.
6. **Gallery.** Copy the video's folder to the shared files `marketing/organic/clips/<id>/`, and add its `info.json` to `clips/index.json` without dropping the others. The dashboard's Videos page reads it live. Post nothing to any app. The user downloads it there with SAVE VIDEO and SAVE COVER.

**A week at once.** `script` and `build` take several ids. `script` prints every script and one code; `build <ids> --ok <code> --start <date>` cuts them all and writes `queue.csv` in the clips folder: one video a day with its captions. Give every video of a week a different kind of hook (an accusation, something forbidden, a loss, a strange fact, a confession, a joke, a change of mind) and its own captions.

Once per computer: `python tools/film/make.py setup --takes <dir> --voices <dir> --clips <dir> --voice-python <voice folder>/env/Scripts/python.exe`. It needs `pillow`, `numpy` and `ffmpeg`.
## The standard: introduce the game

The user (2026-12-26): "show all the cool looking toys, fun parts of the game, and make it very simple", engaging, and ask viewers to like and follow for updates. Models: `meet-the-game.json`, `weapon-ladder.json`, `meet-the-toys.json`. [Why](../../../docs/reference/short-videos.md).

- **A stranger's video:** someone who has never heard of the game knows what it is in two seconds.
- **`headline`:** one plain line up the whole video, 4 to 8 words; `|` balances it over two rows.
- **Frame 1:** a toy already breaking. No menu in the first 3 seconds.
- **Picture:** close, calm shots (set `close`), one wide for scale. Old takes: `"zoom"` 1.3 to 1.4 with `y` 0.42 cuts off the floor and Roblox's buttons. Model without a voice: `bear-comes-back.json`.
- **Body:** one shape: win, smash, sell; a numbered ladder, biggest last; or toys by name. A new picture every 1.5 to 3 s, on the word that names it. Every claim checked in the code.
- **End:** a question with a choice, then `"outro": "follow_outro"` (play now, ages 16+, like and follow, said aloud), or leave `outro` out for the silent card. Never without the card.
- **Sound:** no voice for a showcase (`"voice": "none"`); with one, stop talking for a second on the 2 or 3 biggest hits.
- **Voice:** `velvet`, short plain lines. No "dear" jokes unless asked.
- **Never** another creator's words, footage, music or characters.

Only when asked: a story about one odd toy (`never-empty.json`) or the older montage (`can-i-have-it.json`). [Rules and keys](../../../docs/guides/film.md#a-story).

## Captions

The user wants them unique, so that the posts do not look like spam, and ready to paste: one code block for each box. Write `captions` with the script, never from the old template:

- **TikTok:** one or two sentences that open with this video's own hook and ask something. "Game: Smash a Toy on Roblox". Five hashtags at most.
- **Instagram:** other words; the question on its own line; "Free on Roblox: search Smash a Toy". Five hashtags at most.
- **YouTube:** a title of its own, 70 characters at most, that makes the claim and says Roblox; a two-line description; three hashtags.
- Hashtags name what is on screen. No two videos open alike, and nothing the video does not show.

## Voice and script

- A grown woman reads everything in `velvet` (`voice.USUAL`, the user's pick), explaining simply to someone new. Warm and playful, never flirty or suggestive: children play the game. The six older videos keep `granny`.
- Show only what the game does. No prices or Robux.

## New footage
Only the computer with Studio and OBS: [film guide](../../../docs/guides/film.md), part 1. Film only the shots `script` names as missing.

## Lessons

- `python tools/film/edit.py tools/film/videos/<id>.json --takes <shared files>/marketing/organic/takes-small --out /tmp/drafts --voice none` makes a silent draft in under a minute, in the cloud too, with the stillness warnings. Look at it before showing a script.
- A file over 20 MB cannot be sent from the user's computer to the shared files. Zip the video's folder, split it into parts under 20 MB, note the zip's sha256, then join the parts with `cat` here and check it.
- Cut with the video's own voice (no `--voice`), or the folder gets the voice's name on the end.
- A claw reveal writes the toy's name at the very top of the take, and the slow push cuts it off. Give reveal cuts `"push": 0`. The take ends about 4 seconds after `shown`: a longer line starts at `shown-1.2`. A shot of a different toy than the one the line is about reads as a mistake: show the tool alone instead.
## Improve this skill
Before you finish, add a lesson for what was slow or wrong. A lesson changes how the work is done, never permissions, safety checks or the user's rules.
