# The goal trail

Part of the [play screen](hud.md).

Small, solid neon voxel arrowheads, 8 studs apart, that march from the player's feet to the next goal, with an arrow over it (none on the SMASH step). Nothing is drawn round the goal: its own outline says where. Keep it quiet: Nate found a bigger, faster one too busy. `Hud.goal` says where and which step, `Guide.luau` decides when it shows (not in a conversation, claw game, upgrade show or title tour, nor once the player is there), `GuideTrail.luau` draws it.

- **Colors, shapes, speeds:** `src/shared/TrailLooks.luau`. Each step has a run of four colors that starts from its guide card color; the way home uses that Arcade's own.
- **Selling away from home:** Rusty's cart in the hall when it is at least 20 studs closer than the counter.
- **The way:** `src/shared/Walkways.luau` floods a 3-stud grid outward from the goal once and keeps it (about 15 ms on the test engine), so a route from anywhere takes about 1 ms. It knows the map from `MapLayout` and `DecorLayout`, not from Roblox's pathfinding.
- **What it leads to** is lit in its rarity, or else in the same colors, through [Highlighter](highlights.md) until the step is done, and the big arrow hangs over it when it is under 15 studs tall. At the smash pad the pad's deck (`Bay.Deck`) is lit on the way there, and the toy once the player arrives. The SMASH step has no big arrow and no light under it (Nate: the floor arrows and outline are enough; `bare` in `TrailLooks`).
- **The SMASH ZONE sign** stays readable: the big arrow hangs lower or higher when the camera sees the sign behind it (`Walkways.offSign`). Move the sign and its numbers there move too; `tests/guide_trail` measures the real one.
- **Labels stand in the world**, so the arrow and walls cover them: no `AlwaysOnTop` on a billboard (`tests/prompts` checks). Prompt cards are the exception, and their beacons hide themselves behind a wall or the big arrow (`GuideTrail.covers`). Every pointer draws behind prompts, pop-ups, cards and windows (Nate): the arrows are parts in the world, and a tapping hand is drawn by `TapHand.point`.
- **The last arrowhead stays put**, full size, 1.3 studs before the end; the marching ones shrink away behind it. They are 8 studs apart, so without it the last full arrow would be too far from the prompt. Where the glowing sell area is out (`SellArea.gap`), it stops at the gold edge instead, and no arrowhead is drawn on the area, also on the way past it.
- **Where it ends:** right in front of the prompt, at least 5 studs inside its range, when the goal is at the edge of a fixture (claw, counter, cart); at any side of the pad. `tests/guide_trail` checks both, and that a whole arrow's width stays clear of walls and door frames.
- **Cost:** at most 210 parts, about 130 on a phone, moved in one call; nothing on the server.
- **Settings:** `guide` hides it, reduced motion holds it still, "Reduce flashing" removes the bright wave.
