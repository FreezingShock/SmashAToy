# Music

Calm, bouncy synth jazz made entirely by code. `src/shared/Songs.luau` says which songs belong to which part of the game; `src/client/Music.luau` plays them. Sound effects are in [sounds](sounds.md).

## Which song plays

| Section | When | Songs |
|---|---|---|
| title | The title screen | Neon After Closing, Token Lounge |
| hall | Out in the hall | Token Lounge, Neon After Closing |
| room | In any Arcade | Corner Booth, Slow Quarters |
| smash | From 2.5 seconds after the first hit until 14 seconds after the last hit | Loose Change, Happy Little Pieces |
| claw | A claw game, until 10 seconds after it | Steady Hands, Slow Quarters |
| below | The galaxy room (`below = true`) | Deep Shelf, a loop with no beginning or end |

- A new section fades its song in over 3 seconds while the old one fades out. A song both sections have just plays on.
- The song that was left keeps its place and goes on from there, unless it was nearly over (`Songs.Leftover`).
- Every song ends with a slow outro. The next one starts over its last chord (`Songs.Overlap`).

## With the other sounds

- The Music row in settings is its own level (`Settings.get("music")`), 50% to begin with.
- `Fx.play` tells `Music.heard` about each sound. Those in `Songs.Ducks` push the music down for a moment.
- An open window or a conversation muffles it, as if from the next room. The Studio sound picker silences it.
- Call `Music.hit()` for something that should count as smashing. Another machine with a game of its own passes `claw = true` to `Music.update` in `init.client.luau`.

## Making songs

Nate wants the songs clearly distinct: no two share a lead instrument, a beat or a shape.

| Song | Lead | Beat | Shape |
|---|---|---|---|
| Token Lounge | Square synth, horn | Drum machine | Synth stabs and a bass that hops octaves |
| Neon After Closing | Piano, breathy tenor | Brushes, 88 | Piano alone first and last |
| Corner Booth | Nylon guitar, whistling | Finger snaps | A four-bar loop whose parts come and go |
| Slow Quarters | Flute, celesta | Tiny and straight, 88 | A music box opens and shuts it |
| Loose Change | Organ | Ride cymbal shuffle | Minor, with a bass solo |
| Happy Little Pieces | Marimba, game beeps | Claps, two-beat | Leads take turns, then up a key |
| Steady Hands | Vibes | Hand drums | One bass riff, a drum break in the middle |

Nate's reference is the day themes of the Roblox game 3008 (uglyburger0). We take their habits, not their notes: the music is copyrighted and our art is original. From [Hooktheory](https://www.hooktheory.com/theorytab/artist/uglyburger0) and [Tunebat](https://tunebat.com/Info/Monday-Theme-Uglyburger0/0b3F6hAcrjp4q8BFeYXDsh):

- 4/4 at 94 beats a minute, Sunday at 88. Mostly major, Tuesday minor. Synthetic sounds, cheerful.
- Short loops of seventh chords around the fourth and second chords, often a seventh and then the plainer chord, seldom resting on home.
- Hooks that move by step in a narrow range, on notes of the chord, with some syncopation, repeated a lot.
- Friday is the exception: a busy, wide tune. Happy Little Pieces takes that role, Loose Change takes Tuesday's.

`python3 tools/music/make.py [id ...]` records `art/music/<id>.ogg` (numpy, scipy and ffmpeg; under two minutes for all). `--check` only checks length and that long notes fit their chords.

- `songs.py`: chords, tunes and who plays each part. `band.py`: how a feel (waltz, shuffle and so on) is played, solos and the mix. `synth.py`: the instruments, from sines and noise.
- A new song: add it to `songs.py`, `Songs.List` and a section, make it, then `lune run tests/music`.
- Roblox takes up to 7 minutes and 20 MB a file ([docs](https://create.roblox.com/docs/audio/assets)).

## The rebirth trip

`tools/music/rebirth.py [id ...]` makes everything heard there: Deep Shelf, the ascension piece, and the sounds in `Sounds.Trip` (one version each, so not in the picker). All of it is in D and shares one rising call, D A C E, so a sting fits over any bar of the loop.

- Ascension is cut to the camera. `CUES` holds when the climb starts, daylight comes, the body rebuilds and the pad slams, in seconds after the hatch opens. When the camera changes, change those and `DOORS`/`DOWN`, then run it again.
- `Music.prepare()` loads both pieces; call it when the rebirth window opens. `Music.moment("ascension")` starts it at once and stops every song; `Music.moment(nil)` ends it for a skip. The next song comes in over its tail (`tail` in `Songs.List`).
- `hush = true` during the dive, `below = true` from arriving until the hatch.
- Stings by price in Stars: `star_buy_1` up to 3, `star_buy_2` up to 8, `star_buy_3` for the three big ones.
- `tools/music/trip.py out.mp3` mixes the whole trip at the game's volumes, to hear it or to lay under a film.

## Into the game

All nine songs and the rebirth sounds are uploaded to the group that owns the game (2026-12-23); the ids are in `src/shared/SongIds.luau` and `SoundIds.luau`. A file made again needs Nate's yes, a new upload and its new id, or everyone keeps hearing the old one. To hear a new version first, take its id out: Studio then plays the local copy that `tools/studio/sounds.sh` makes (`sync.sh` runs it).
