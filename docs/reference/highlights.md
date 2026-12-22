# Highlights

One system lights things up: a voxel outline in gradient colors that move in steps. `src/client/Highlighter.luau` decides what is lit, `src/shared/VoxelShell.luau` works out the outline, `src/client/GlowBars.luau` draws it. Never make a Roblox `Highlight`.

```lua
local Highlighter = require(script.Parent.Highlighter)
Highlighter.set("goal", { model = machine, colors = look.colors, priority = Highlighter.Priority.goal })
Highlighter.set("goal", { frame = cframe, size = Vector3.new(12, 14, 2), colors = look.colors }) -- a place with no model
Highlighter.set("goal", nil)      -- fades out
Highlighter.top("goal")           -- the middle of its top, or nil while it is being worked out
Highlighter.rarity(model)         -- the dark to light colors of its own rarity, or nil: colors = Highlighter.rarity(model) or look.colors
Highlighter.pile(true)            -- loose parts are the goal: they glow stronger until nil
```

- `set` is safe to call every frame. The first argument names who is asking; one asker lights one thing. Keep the same `colors` table between calls, since a new table is mixed again.
- `model` is any Model or part in the workspace. When it leaves, its light goes by itself.
- Optional: `strength` 0 to 1 (thickness), `speed` (color runs a second, 0.35), `range` (studs, 130), `priority`. When two askers light the same model, the higher shows: trait 1, prompt 2, claw 3, goal 4.
- It is hidden by walls, like any part.
- Colors: `src/shared/GlowLooks.luau`. `rarity(name)` and `of(color)` run from a dark to a light version of one color; `dim(color)` leaves out the light end. A model says its rarity with a `Rarity` attribute on itself or its parent (claw machines and toys do).
- A stand full of small things becomes a tangle. Set the attribute `WholeGlow` on its model and it gets one simple outline: thin parts and models inside it do not count.
- Under 5 studs across (a toy in the claw machine) the outline is coarser, with no soft block and no wave of light. Studio's bloom turned such a toy white.
- Reduce flashing nearly stops the colors and drops the wave of light. Reduced motion also drops the sweep in and out.

## Who asks today

| Asker | Lights |
|---|---|
| `Guide` | What the goal trail leads to (claw machine, toy, counter, Rusty, Arcade door): in its rarity, or else in the trail's colors; loose parts through `pile` |
| `GuideTrail` | The big arrow over the goal, in the trail's colors |
| `Prompts` | The thing whose card is open, in its rarity, or else in the card's color, dark to light |
| `ClawGame` | The toy under the claw, in its rarity, dimmed |
| `Auras` | Toys with a trait, in the trait's colors |
| `Voxels` through `PileGlow` | Loose parts, in the rarity of the toy they came from; Cores gold, red with a full bag |

## Loose parts

`PileGlow` gives each piece one glowing block for its whole life. In the air it is a clear shell round the piece; on landing it drops to a slab that splashes out and draws in; picked up, `PileGlow.pass` hands it to the flight and it stays on, shrinking with the piece, until it is in the bag. The nearest `Config.Debris.Outlines` also wear a voxel outline and keep it as they fly; `FlyOutlines` limits how many more can put one on in the air. Pieces breaking off a toy get few, thin ones until they land (`THROWN`, `FAINT`), so a big break does not look busy.

A Core is small and worth the most, so it gets more: a bold gold outline with a soft block, a wider slab, a ring that spreads over the floor, and a stepped beam that climbs past the parts round it. The beam goes out when the Core flies off. Reduce flashing keeps the beam and stops the ring and the swell.

## How it stays cheap

- An outline is worked out once, on a grid laid on the model's own faces, in slices of 1.5 ms a frame. It is done again only when a part moved against the others, came or went, and takes at most 3% of the time.
- Only the bars on the silhouette are drawn; which ones those are costs two comparisons a bar.
- The blocks are pooled neon Parts, at most 1,300 on a computer and 340 on a phone for everything together. Phones get coarser outlines without the soft outer block. Roblox's `Highlight` costs a draw call for each object and an extra pass over the whole screen, and only 255 show ([docs](https://create.roblox.com/docs/reference/engine/classes/Highlight), [announcement](https://devforum.roblox.com/t/lights-camera-more-highlights/4061534)).
- Moving ornaments on machines (`PartAnim`) are left out, or a turning crown would have the machine measured all day.
- Anything over 34 studs or 900 parts is not outlined.

## See it

`lune run tools/highlights/film /tmp/h.jsonl new 7`, then `node tools/weapons/render.mjs /tmp/h.jsonl /tmp/h.mp4`. `old` instead of `new` films a stand-in for Roblox's Highlight. Add `claw_rare_2 fly` for loose parts of every rarity flying to a player, `rarity` for a row of machines, `stands` for Penny's counter and small toys.
