# Music

Calm synth jazz made entirely by code. `src/shared/Songs.luau` says which songs belong to which part of the game; `src/client/Music.luau` plays them. Sound effects are in [sounds](sounds.md).

## Which song plays

| Section | When | Songs |
|---|---|---|
| title | The title screen | Neon After Closing, Token Lounge |
| hall | Out in the hall | Token Lounge, Neon After Closing |
| room | In any Arcade | Corner Booth, Slow Quarters |
| smash | From 2.5 seconds after the first hit until 14 seconds after the last hit | Loose Change, Happy Little Pieces |
| claw | A claw game, until 10 seconds after it | Steady Hands, Slow Quarters |

- A new section fades its song in over 3 seconds while the old one fades out. A song both sections have just plays on.
- The song that was left keeps its place and goes on from there, unless it was nearly over (`Songs.Leftover`).
- Every song ends with a slow outro. The next one starts over its last chord (`Songs.Overlap`).

## With the other sounds

- The Music row in settings is its own level (`Settings.get("music")`), 50% to begin with.
- `Fx.play` tells `Music.heard` about each sound. Those in `Songs.Ducks` push the music down for a moment.
- An open window or a conversation muffles it, as if from the next room. The Studio sound picker silences it.
- Call `Music.hit()` for something that should count as smashing. Another machine with a game of its own passes `claw = true` to `Music.update` in `init.client.luau`.

## Making songs

`python3 tools/music/make.py [id ...]` records `art/music/<id>.ogg` (numpy, scipy and ffmpeg; under two minutes for all). `--check` only checks length and that long notes fit their chords.

- `songs.py`: chords, tunes and who plays each part. `band.py`: how a feel (hop, swing, ballad, bossa) is played, solos and the mix. `synth.py`: the instruments, from sines and noise.
- A new song: add it to `songs.py`, `Songs.List` and a section, make it, then `lune run tests/music`.
- Roblox takes up to 7 minutes and 20 MB a file ([docs](https://create.roblox.com/docs/audio/assets)).

## Into the game

Studio plays local copies that `tools/studio/sounds.sh` makes (`sync.sh` runs it). Whether Studio plays files from there is not confirmed ([sounds](sounds.md)). Live servers are silent until the files are uploaded, with Nate's yes, and the ids are in `src/shared/SongIds.luau` as `token_lounge = id`.
