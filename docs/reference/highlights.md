# Highlights

One system lights things up: a voxel outline in gradient colors that move in steps. `src/client/Highlighter.luau` decides what is lit, `src/shared/Outline.luau` works out where the line runs, `src/client/GlowBars.luau` draws it. Never make a Roblox `Highlight`. A thing is traced again when parts come or go or the camera moves round it; a shake of the whole thing is carried by its blocks, and a thing that keeps changing (a machine's crown, a toy being broken) is traced at most four times a second; a line on a part that broke off goes out at once.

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
- New models need nothing special. `tests/outlines.luau` picks up every toy, everything in the model catalog and every character by itself.
- Under 5 studs across (a toy in the claw machine) there is no soft block and no wave of light. Studio's bloom turned such a toy white.
- Reduce flashing nearly stops the colors and drops the wave of light. Reduced motion also drops the sweep in and out.

## Who asks today

| Asker | Lights |
|---|---|
| `Guide` | What the goal trail leads to (claw machine, smash pad and then its toy, counter, Rusty, Arcade door): in its rarity, or else in the trail's colors; loose parts through `pile` |
| `Prompts` | The thing whose card is open, in its rarity, or else in the card's color, dark to light |
| `ClawGame` | The toy under the claw, in its rarity, dimmed |
| `Auras` | Toys with a trait, in the trait's colors with a dark end and no white (`GlowLooks.cycle`) |
| `Voxels` through `PileGlow` | Loose parts, in the rarity of the toy they came from; Cores gold, red with a full bag |

## Loose parts

`PileGlow` gives each piece one glowing block for its whole life. In the air it is a clear shell round the piece; on landing it drops to a slab that splashes out and draws in; picked up, `PileGlow.pass` hands it to the flight and it stays on, shrinking with the piece, until it is in the bag. The nearest `Config.Debris.Outlines` on a small pile also wear a voxel outline and keep it as they fly; `FlyOutlines` limits how many more can put one on in the air. Pieces breaking off a toy get few, thin ones until they land (`THROWN`, `FAINT`), so a big break does not look busy.

From 14 parts at rest the pile calms down in steps, until at 70 only the 12 nearest the player (6 on a phone) wear an outline, a thinner one, and the slabs are narrow and leave out their light end (`CROWD_*` in `PileGlow`). A pile of Common parts was one white tangle before. Cores and parts in the air do not calm down.

A Core is small and worth the most, so it gets more: a bold outline in dark orange with a soft block (gold on a gold Core cannot be seen), a wider slab, a ring that spreads over the floor, and a stepped beam that climbs past the parts round it. The beam goes out when the Core flies off. Reduce flashing keeps the beam and stops the ring and the swell.

## Why the line fits

Blocks only ever sit on the edges of the model's own parts, a tenth over the edge and the rest outside, so there is no air between. An edge gets a line when one of its two sides faces the camera and the other does not, and when just past it there is nothing of the model. The second question is answered by a small flat picture of the whole model, the mask, which is what keeps lines off the front. Slits and little windows in the mask are filled in; a big opening is outlined too.

`lune run tests/outlines [part of a name]` draws each model and its line from several sides with a separate ray-cast and fails when the line misses over 10% of the edge, or more than 5% of it is on the front or 2% in the air. Run it after changing any of this. If a new model fails, look at the model for parts that nothing holds up before you loosen a number.

## How it stays cheap

- An outline is traced again when the camera moved by 2% of its distance or a part moved, one model at a time, in slices of 2.5 ms a frame (1.5 on a phone) and at most a fifth of the time for one model (a twelfth). In between the blocks ride on their parts, so moving things keep their line.
- Blocks that did not change place are left alone. Things far away get the simpler outline.
- The blocks are pooled neon Parts, at most 1,800 on a computer and 340 on a phone for everything together. `GlowBars.allot` shares them out by priority, then by distance: an outline is shown whole or not at all, and soft blocks come last. One with no room keeps its trace and comes back when there is room, and a trace that finds nothing to draw is tried again no sooner than a quarter second later. Phones get coarser outlines without the soft outer block. Roblox's `Highlight` costs a draw call for each object and an extra pass over the whole screen, and only 255 show ([docs](https://create.roblox.com/docs/reference/engine/classes/Highlight), [announcement](https://devforum.roblox.com/t/lights-camera-more-highlights/4061534)).
- Anything over 34 studs or 900 parts is not outlined.

## See it

`lune run tools/highlights/film /tmp/h.jsonl new 7`, then `node tools/weapons/render.mjs /tmp/h.jsonl /tmp/h.mp4`. `old` instead of `new` films a stand-in for Roblox's Highlight. Add `claw_rare_2 fly` for loose parts of every rarity flying to a player, `rarity` for a row of machines, `stands` for Penny's counter and small toys, `traits` for toys of three sizes in every trait's colors.
