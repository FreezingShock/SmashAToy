# Tycoon: the build buttons

A new player's Arcade starts empty. Stepping on a button on the floor buys a thing, which builds itself out of the button. On the first arrival the smash zone builds itself and the toy drops; the sell stand, behind the player, builds itself once they turn to it.

**Read:** [economy](economy.md) before a price; [map](map.md) before moving anything in the room; [ui](../reference/ui.md) for the billboard.

**Check:** `bash tools/test.sh builds goals rules start gear_stands map flicker crew guide_trail moving_in join_sounds`. Then look at it: "Build buttons" in [previews](../guides/previews.md).

## Rules

- `Builds.List` is the whole order: what waits for what, where the button lies, its picture. At most three buttons show, plus the VIP ones.
- Button colors are Nate's: green when a step buys it, red when it cannot be paid for, gold for what only a VIP gets, grey while it waits for a better claw machine. The billboard says the same in words, with the coins still missing.
- The Golden Arch and then the Golden Stand are VIP's: free for them, never sold for coins. For anyone else the button says what VIP gives and opens nothing. Coins instead would be a price in `Economy.Builds` and `vip = nil` on the row.
- `server/Gold` builds both as one model each in the room's `Decor` (`Arch`, `GoldStand`), though parts of them stand in the hall. The statue's own pedestal is recolored (`Statues.gild`), not rebuilt.
- The server furnishes a room when somebody moves in and empties it when they leave (`World.furnish`, `World.strip`): a free room is its shell, front and smash zone. An owned room has every thing standing and says what is built in its `Built` attribute; each screen hides the rest (`Unbuilt`).
- A furnished room builds itself in with voxels (`Builds` `moveIn`): the owner's as PLAY flies the camera in, claw first, and anyone's that a screen saw empty. About 3.5 s. It plays no upgrade sounds, only `Fx.block`: quiet positional knocks, four voices at most (Nate, 12-25). `Furnished` is set last. The DevFlags switch `movein` turns it off, as the tests do.
- A client thing placed round the furnishings is placed again when `Furnished` changes (`ArcadeShow`). Server code that hooks a room's prompts uses `World.whenFurnished`.
- Messages about a thing that is not built are turned away by `BuildPads.allows`. Add a line there for a new thing with a message of its own.
- Buying is instant (Nate): the server looks at the buttons every frame, the whole plate counts (`Builds.Reach`), the click is the player's own screen's, and the lead-in before the tiles fly stays short (`BuildShow.Times`).
- `data.built` is a map of ids. Never rename an id. A save from before the buttons keeps its whole Arcade (`BEFORE` in `Builds`, frozen); it gets the arch only if its Arcade had grown enough to have one.
- What is built stays through a rebirth, except the Toy Cannon, whose button comes back.
- The claw machine never costs more than the player has, so nobody is stuck.

## Adding a thing

1. A row in `Builds.List`, a price in `Economy.Builds`, a way to build in `BuildShow.Looks`, a picture in `BuildIcons` if none fits.
2. Its parts' place in `Builds.thingOf`, by the name of the model under the room.
3. If a client module puts things of its own there, it asks `Unbuilt.stands` first.

## Lessons

- A prompt's beacon and card are in `PlayerGui`, so hiding the room's parts does not hide them. `Unbuilt` sets the prompt's reach to 0 and `Prompts` draws no beacon for it. Anything else drawn from `PlayerGui` over a thing has to ask too.
- Tiles fill a block exactly, so the real part replaces them without a visible change. Neon parts keep their tiles, dark, until the lamps come on: that way the real part's color is never touched.
- A move is cheap; a new size or color is not. Tiles change both in five steps.
- Two shows at once share the pool of tiles. Whatever lies on the floor must clear the neon lines there (`flicker` finds it).
- A billboard hangs on its own upright `SignHook`, not on the button's tipped collar (lessons, 12-26).
- The billboards may not be AlwaysOnTop (`prompts` checks it): walls and the goal arrow have to cover them. Roblox itself drops a press where something solid covers one; do not raycast from a billboard button's `input.Position`, which is local to the billboard. And your own name plate steps aside while it would lie over one (`BuildButtons.overlaps`).
- A billboard grows in three steps by walking distance (`BuildSign.stageAt`): name and price; then the line and rarity; then BUILD, saving bar, VIP perks. It shrinks with camera distance, pops in and out, and a click buys (Nate). `stack` moves a farther billboard up when a nearer one would cover it, or hides it when that would put it under the health bar.
- White pictures wash out on a lit cap without a dark edge.

## Gaps

- Not seen yet: two players, and a real phone.
- The Toy Cannon and the Rebirth Gate are not in the economy sim's buttons.
- Left for later: more room. Looks are their own system: [arcade_looks](arcade_looks.md).

## Files

| File | Job |
|---|---|
| `src/shared/Builds.luau` | Pure: the list, what is offered, prices, colors, old saves |
| `src/shared/BuildIcons.luau` | The white pictures on the caps |
| `src/shared/BuildShow.luau` | Pure: how the tiles fly, land and fill a part |
| `src/server/BuildPads.luau` | Stepping on a button or clicking its billboard; what may be used before it is built |
| `src/server/Features/Builds.luau` | The message a click sends |
| `src/server/Gold.luau` | What the two VIP buttons build |
| `src/client/GoldGlow.luau` | The sparkles round them |
| `src/client/Unbuilt.luau` | Hides what a room has not built |
| `src/client/Builds.luau` | The buttons of your own room, and every room's builds |
| `src/client/BuildButton.luau` | The button itself |
| `src/client/BuildSign.luau` | The billboard over it |
