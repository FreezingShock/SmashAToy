# Highlights

One system lights things up: a voxel outline in gradient colors that move in steps. `src/client/Highlighter.luau` decides what is lit, `src/shared/VoxelShell.luau` works out the outline, `src/client/GlowBars.luau` draws it. Never make a Roblox `Highlight`.

```lua
local Highlighter = require(script.Parent.Highlighter)
Highlighter.set("goal", { model = machine, colors = look.colors, priority = Highlighter.Priority.goal })
Highlighter.set("goal", { frame = cframe, size = Vector3.new(12, 14, 2), colors = look.colors }) -- a place with no model
Highlighter.set("goal", nil)      -- fades out
Highlighter.top("goal")           -- the middle of its top, or nil while it is being worked out
Highlighter.pile(look.colors)     -- loose parts; nil for their own colors
```

- `set` is safe to call every frame. The first argument names who is asking; one asker lights one thing. Keep the same `colors` table between calls, since a new table is mixed again.
- `model` is any Model or part in the workspace. When it leaves, its light goes by itself.
- Optional: `strength` 0 to 1 (thickness), `speed` (color runs a second, 0.35), `range` (studs, 130), `priority`. When two askers light the same model, the higher shows: trait 1, prompt 2, claw 3, goal 4.
- It is hidden by walls, like any part.
- Reduce flashing nearly stops the colors and drops the wave of light. Reduced motion also drops the sweep in and out.

## Who asks today

| Asker | Lights |
|---|---|
| `Guide` | What the goal trail leads to (claw machine, toy, counter, Rusty, Arcade door), in the trail's colors; loose parts through `pile` |
| `GuideTrail` | The big arrow over the goal |
| `Prompts` | The thing whose card is open, in the card's color |
| `ClawGame` | The toy under the claw |
| `Auras` | Toys with a trait, in the trait's colors |
| `Voxels` through `PileGlow` | Loose parts: a slab under each, an outline on the nearest `Config.Debris.Outlines` |

## How it stays cheap

- An outline is worked out once, on a grid laid on the model's own faces, in slices of 1.5 ms a frame. It is done again only when a part moved against the others, came or went, and takes at most 3% of the time.
- Only the bars on the silhouette are drawn; which ones those are costs two comparisons a bar.
- The blocks are pooled neon Parts, at most 1,300 on a computer and 340 on a phone for everything together. Phones get coarser outlines without the soft outer block. Roblox's `Highlight` costs a draw call for each object and an extra pass over the whole screen, and only 255 show ([docs](https://create.roblox.com/docs/reference/engine/classes/Highlight), [announcement](https://devforum.roblox.com/t/lights-camera-more-highlights/4061534)).
- Moving ornaments on machines (`PartAnim`) are left out, or a turning crown would have the machine measured all day.
- Anything over 34 studs or 900 parts is not outlined.

## See it

`lune run tools/highlights/film /tmp/h.jsonl new 7`, then `node tools/weapons/render.mjs /tmp/h.jsonl /tmp/h.mp4`. `old` instead of `new` films a stand-in for Roblox's Highlight.
