# Finishing a thumbnail (`finish.py`)

Everything done after the 3D render: grade, background blur, glow, outlines, captions, arrows, bursts, sparks, coins, badges and splits. Plain Python with Pillow and numpy, no Blender. A change of words or colour takes seconds and no re-render.

```
python finish.py finishes/you.json --shot <shot folder> --out thumb.png
python finish.py finishes/you.json --render shot.png --mask shot-mask.png --out thumb.png
python finish.py finishes/before-after.json --shot <weak> --shot <strong> --out thumb.png
```

## Input

- **Shot folder** (best): 1920x1080 RGBA layers and `shot.json`: `layers` [{file, role}] back to front, roles `back`, `scenery`, `toy`, `player`, `front`; optional `faces` and `words_room` boxes [x0, y0, x1, y1]. No outlines, filters or words baked in.
- **Render and mask**: red = player and tool, green = toy, blue = loose things in front. `outline.save_png(path, outline.subject_mask(ids, depth))` writes it from `thumb.py`'s id render. Turn that recipe's own `outline` widths to 0, or the lines are drawn twice.
- **Render alone**: grade and overlays only.

## Recipe (`finishes/*.json`)

Positions are pixels of a 1920x1080 frame.

- `look`: `punchy` (default), `bright`, `spotlight`, `none`, or {base, ...} with any number from `LOOKS`.
- `captions`: [{text, style, at | corner | room, size, max_width, tilt, behind, icon}]. `behind` (default true) puts the player and toy over the word. `room: 0` is the shot's first `words_room`. `icon: "coin"` adds the game's coin.
- Styles: `yellow` (Nate's approved one), `shout` (white, thick black edge), `rainbow` (rare or huge), `money` (green), `icon` (the game icon's gold word with a dark and a thick white line), `white`, `red`, `fire`, `blue`.
- `outlines`: {player, object: {color, width, gap}}; `gap` keeps a dark line that many pixels wide between a toy and a line of nearly its own color. `glow`: {around: player | object | both, color, width, soft}. `shadow`: {} puts a soft shadow under both, as on the icon. The icon look is `gap` 8 inside a white line of 26 to 28 on both, with `shadow` and `glow`: copy `finishes/smash-hamster.json`.
- `bursts`: [{kind: spikes | rays, at, radius, color, alpha}], always behind the subjects.
- `arrows`: [{from, to, bend, width, color}]. `sparks`: [{at, spread, count, size}]. `coins`: {at: [[x, y, radius, tilt]]}.
- `badges`: {kind: burst | pill | key, text, at, radius}. `key` draws a prompt such as E SELL.
- `split`: two entries {centre, saturation, brightness}: the weak half on the left.

**A before and after is one character.** Both halves of a split (NOOB and PRO, poor and rich) show the same person: same skin, face and hair. Only their gear, pose, mood and surroundings change. Two different people read as a judgement about them.

**Keep Nate's look:** flat bright `yellow` words and a pure white player line. A flat render that already has its lines needs `outlines` {player: {width: 5}, object: {width: 4}} and `sharpen: 0`, so they are cleaned up and not redrawn.

## What to make (from `marketing/research/` in the shared files, 2026-12-26)

- One thing to look at, then at most one or two short captions along the top. A number (`+1,200` with the coin, `1 in 4,000`) is the usual caption in games like ours; YOU is used by a few very big ones; SMASH and $$$ are Nate's own ask, so test them against a number.
- A number is a claim: take it from `src/shared/Economy.luau` and match the toy in the picture. Money is the game's coin.
- Coins come out of the broken toy, never out of the claw machine (Roblox bars gambling pictures).

## Checks

The command prints `FIX:` for a word under 20 px tall on a 360 px phone tile, in the bottom strip Roblox covers, mostly hidden, on a face, for too many words, or for an arrow that ends on nothing. Still look at it small: it cannot judge clutter.

Fonts: Luckiest Guy (`fonts/`, Apache 2.0, commercial use allowed). `title.py` and `outline.py` still serve `thumb.py` as before.
