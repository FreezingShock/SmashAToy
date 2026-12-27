# Short videos: what works, measured

Read on 2026-12-26 and 27: ten videos of @kiniasstudio, 19 from nine other Roblox developer accounts and 12 from small studios, smashing, toy and claw accounts outside Roblox. The full breakdowns are in the project's shared files, `marketing/research/viral-roblox/` and `viral-games/`. Techniques only: never anyone's words, footage, music or characters.

How sure: pictures every 0.4 to 2 seconds, cuts, loudness, caption tracks or a speech model, view counts on the day. Nobody listened. These are habits of videos that did well beside the same account's weak ones, not proof of cause.

## The rules that came out of it

1. **Frame 1 is the best thing, already happening.** One account, same week, same footage: opening wide on the whole lit market with a line saying what the game is, 785K; opening on a delivery truck with "BUY STANDS and...", 24K. A chess clip reaching its fight by second 4, 2.25M; a 30 s cut still in menus at second 11, 133K.
2. **One plain headline says what you are watching**, from frame 1 to the end: "Day 16 of making a virus game", "a survival horror game where a monster steals your eye".
3. **A narrator is optional.** 25 of the 31 videos outside kiniasstudio had nobody explaining. Where one does it well, it introduces the game: a complaint the viewer shares, "so we made", the name, four characters at 4 s each, "which one would you pick?" (997K, against 20K to 130K).
4. **Something to see the top of:** weak to strong, small to huge, Level 1 to 4, or "will it survive?" with a tick or a cross. Keep the camera alike from step to step, so that the change is the story. Biggest last.
5. **A tour gets one verb a section:** build, place, serve, upgrade.
6. **Change the picture every 1.5 to 3 seconds**, on the word that names it.
7. **The thing's own sounds are loud.** Music stays under them.
8. **Short text:** headline 6 to 12 words, labels 1 to 3.
9. **The ask is short and last.** Breakouts put "follow for updates" in the post text and spend no video time on it. Ours is one card, under 3 seconds, after the question, because the user asked for it.
10. **A reply to a comment, and a numbered series, grow an account.** 422K with "add a bird" pinned on screen (usual: 3K to 10K). A daily "Day N": 240K to 2.6M. Repeating one hit format is no promise: seven repeats got 14K to 53K.
11. **One post a day or fewer.** None of the successful accounts posts many a day.

The user (12-26) wants the first second to show the game's title over gameplay that is easy to read: `"title_for": 1`, on a shot where one toy stands clear before the hit.

## Checked by the tool

The user (2026-12-26): no stretch of capture where nothing happens, "audio and captions making sense and things getting explained". `make.py script` and `build` print `WARN` for these. A warning is read, not obeyed blindly: it does not stop a build.

| Rule | Limit | What to do |
|---|---|---|
| Something is happening | a recording still for 1.5 s; 0.5 s in the first picture (our numbers, from rules 1 and 6) | start the cut just before the hit (`hit-0.4`), or shorten it |
| The opening can be seen | a white flash over a quarter of the picture for 0.3 s of the first 1.5 s | open on a smash without one (the bat, the hammer), not the Mini Nuke |
| Words and picture match | a weapon, toy, claw, sale or Toy Drop is named over another | swap the shot or the line |
| New things are explained | a game word (rebirth, frenzy, colossal, inked, keeper, charm and the like) with no plain words in its line or the next | say what it does, or leave the word out |

Stillness is measured on the recording, so words and zooms drawn on top do not count. Snow, sparkles and neon can pass for movement: look at the draft too. The lists are `WEAPONS`, `PLACES` and `TERMS` in `make.py`; a new weapon or game word goes there.

## What to make

The user (2026-12-26): introduce the game, "show all the cool looking toys, fun parts of the game, and make it very simple", engaging, "ask to like and follow for updates". The velvet voice stays for now; "dear" is no longer the default.

| Kind | Headline | Shape | Model |
|---|---|---|---|
| The game | a game where you smash toys | biggest blast, then win, smash, sell, then the weapons, a choice | `meet-the-game.json` |
| A ladder | small weapons to huge ones | numbered steps, biggest last, "which number?" | `weapon-ladder.json` |
| The toys | toys you can win, then smash | a toy every 2 s by name, smash, "who first?" | `meet-the-toys.json` |
| A reply | the viewer's words | the thing they asked for | |

Kept from the kiniasstudio study: the voice starts on frame 1 with no gaps, captions two or three words at a time low in the picture, one idea a video, the last spoken line is a question.
