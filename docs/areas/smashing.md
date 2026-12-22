# Smashing

Weapons, attacks, shots, break patterns, breaking power, loose parts, reactions, frenzy.

**Read:** [attacks](../reference/attacks.md) for anything a weapon does, [game-feel](../reference/game-feel.md) for feedback.

**Check:** `bash tools/test.sh attacks attacks_seen combos combat_cam pad_edge free_shots shots impacts breaking loose aim toys run`. Then film the weapon: [previews](../guides/previews.md#weapons).

## Rules

- Ask `Breaking.power` how tough a toy is. Never multiply health elsewhere.
- Weapons change break speed only, never what parts sell for. A weak weapon is slow, never useless.
- A new weapon has its own `cut` and its own attack, or it feels like the same hit.
- The server decides the break; the client's jumps round the toy are only on screen.
- Loose pieces are not parts on the server and have no physics. `server/Loose` keeps the list, `shared/VoxelFlight` is the flight as math, and `client/Voxels` draws it for whoever is near. Anything that breaks off, from any toy or feature, goes through `ToyPad.spill` or `Loose.add`.
- Ask `Breaking.power` how tough a toy is. Never multiply health anywhere else.
- Weapons change break speed only, never what parts sell for. Weak is slow, never useless.
- A new weapon needs its own `cut` and attack.
- The server decides the break; the client's jumps round the toy are only on screen.
- Loose pieces are not parts on the server and have no physics. `server/Loose` keeps the list (what each holds, where it lies, when it lands), `shared/VoxelFlight` is the flight as math, and `client/Voxels` draws it for whoever is near. Anything that breaks off, from any toy or feature, goes through `ToyPad.spill` or `Loose.add`.
- Pieces bounce off and rest on the toy (`shared/VoxelBounce`): low and near the sides only; they drop when support breaks.
- The fight camera (`client/CombatCam`) only looks: it never aims, delays or blocks an attack. It never sets `CameraType`. A scene that takes the camera calls `CombatCam.stop()` first.
- Keep the cap per player (`Config.Debris`). Past it, voxels and value fold into an existing piece, so nothing is lost.
- Pieces scale with what broke off (`VoxelsPerPiece`, more on a bigger toy); `tool.pieces` only counts for light hits. More pieces never changes a toy's value or bag space.
- Pieces left lying `GroupAfter` seconds join into piles (server/Loose `merge`), `PilesAtOnce` at a time. Cores never do.
- A big break is placed `PerFrame` pieces a frame (server/Loose `queue`); a piece counts at once but cannot be picked up until it is placed.
- Never give a piece its own Highlight, light, script or loop. The glow is `PileGlow` (effects), price tags go to the nearest pieces only, and a piece lying still costs nothing each frame.
- Every hit on the pad toy shows through `client/Impact`. A new weapon needs a line in `shared/Impacts`.
- Pieces left lying `GroupAfter` seconds join into piles (server/Loose `merge`), `PilesAtOnce` at a time: one go cost a 70 ms frame. Cores never do.
- A big break is placed `PerFrame` pieces a frame (server/Loose `queue`); a piece counts at once but cannot be picked up until it is placed.
- No piece gets its own Highlight, light, script or loop. Glow is `PileGlow`; tags go to the nearest only.
- Picking up fills the bag; coins are paid at the sale. The coin number on tags and beside the bag is what the parts will sell for.

## Lessons

- A click must always do something you can see, with or without a toy near, or weapons look broken.
- Attacks near the toy aim themselves (client/AutoAim). Score aims on 2x2x2 blocks for big toys, because whole voxels cost 15 to 28 ms.
- A new server message needs its line in `client/Messages` (`tests/messages` checks): piles shipped without `merge` because the test fed the drawing code directly.
- Count pieces from the voxels, not per hit, then look at the floor for lines at the edge.
- Ease a camera in angle, height and distance round the toy, as an offset from the player's own view: a straight glide goes through the toy. Move far by a cut with a bounce: Nate got motion sick from sweeps.
- A click must always show something, or weapons look broken.
- Attacks near the toy aim themselves (client/AutoAim). Big toys score aims on 2x2x2 blocks (voxels cost 28 ms).

- A new server message needs its line in `client/Messages` (`tests/messages` checks): piles shipped without `merge` because the test fed the drawing code directly.
- Count pieces from voxels, not hits; a far fling lines them up at the edge.
- Count pieces from the voxels, not per hit, then look at the floor: a far fling lines them all up at the edge.
- A joint turns the body about the hips, not the root part: solve positions from there, or an R15 body misses by a stud.
- Put a hit's burst a stud toward the camera, and its number above the spot, or it hides the hit.
- Pose with angles about the body, not the joint: R6 joints are turned on their sides, and `Rig.luau` already converts. Film both bodies.
- Film pickup with the play screen on top: tag overlaps only show there.
- A key written twice in Config keeps only the last.

## Gaps

- Designed, not built: glass, rubber and metal that break differently.
- 20 of 50 toys change their eyes; the rest only get a mood bubble.
- A stored half-smashed toy is rebuilt by cutting the same number of voxels off the top, not the exact shape.

## Files

| File | Job |
|---|---|
| `src/client/Weapons.luau` | The weapon in hand: equip, aim, hold to swing, cooldowns |
| `src/client/Messages/Smash.luau` | Server messages: swings, hits, smash meter, pickup |
| `src/server/ToyPad.luau` | The toy on the pad: set, `spill`, finish, and the queue feeding it |
| `src/server/Features/Smash.luau` | Messages: a swing, and what a hit does |
| `src/server/Pickup.luau` | Loose parts going into the bag |
| `src/shared/Tools.luau` | Every weapon: price, power, timing, kind, cut |
| `src/shared/Cuts.luau` | Pure: which voxels each hit takes |
| `src/shared/Aim.luau` | Pure: the best spot for a weapon to attack |
| `src/client/AutoAim.luau` | Keeps that spot worked out for the weapon in hand, a little each frame |
| `src/shared/Breaking.luau` | Breaking power: the one place toughness is worked out |
| `src/shared/VoxelGrid.luau` | Pure: carving, merging, falling parts |
| `src/shared/AttackPose.luau` | Reads attack data; its header is the format |
| `src/shared/Attacks/` | One file of timing and poses, or combo style, per weapon |
| `src/shared/Combo.luau` | Pure: makes up every strike of a close-up weapon, and the landing |
| `src/client/Combos.luau` | Which strike is next, and from which side |
| `src/shared/CombatShot.luau` | Pure: the camera angle of every weapon, moment by moment |
| `src/client/CombatCam.luau` | The fight camera: which shot plays, snaps, and staying out of things |
| `src/client/Ghost.luau` | The shape left behind by a blink |
| `src/shared/Shots/` | What weapons shoot, throw and drop, as math |
| `src/shared/Reactions.luau` | Pure: the pad toy's moods and where its eyes are |
| `src/shared/Frenzy.luau` | Pure: the smash meter and its frenzy |
| `src/server/ToolView.luau` | Builds the held weapon and its moving groups |
| `src/server/ToyView.luau` | Turns a voxel grid into parts and keeps them in step |
| `src/server/Loose.luau` | The list of loose pieces: cap, landing spots, pickup, who is told |
| `src/shared/VoxelBounce.luau` | Pure: a thrown piece bouncing off the standing toy, run on the server |
| `src/shared/VoxelFlight.luau` | Pure: how a piece cracks off, flies, bounces, lies and is pulled in |
| `src/client/Voxels.luau` | Draws loose pieces: flights, blasts, crumbs, the pull into the bag |
| `src/client/PriceTag.luau` | The value and bag space over a piece |
| `src/server/Mood.luau` | The toy's changed eyes or mood bubble |
| `src/client/FreeAim.luau` | Where a shot goes with no toy near: the spot clicked |
| `src/client/Facing.luau` | Turns the character to what it shoots at |
| `src/client/PadEdge.luau` | Slides a player who swings out of the toy, to the edge of the pad |
| `src/client/Attack.luau` | Plays an attack on every character nearby |
| `src/client/Attacks/` | Each weapon's own effects |
| `src/client/Shots.luau` | Plays shots with real parts |
| `src/client/Rig.luau` | Poses R6 and R15 bodies |
| `src/client/Chain.luau` | A stick on a chain |
| `src/client/Prop.luau` | A loose copy of a weapon |
| `src/shared/Impacts.luau` | Pure: each weapon's hit colors, how hard a hit reads, the number's words and motion |
| `src/client/Impact.luau` | Draws the hit: glow, ring, bits, and the % and coins number |
| `src/client/React.luau` | Wobble, trembling and squeaks, on this screen only |
| `src/client/Meter.luau` | Feeds the smash meter (drawn by `SmashMeter.luau`, hud) and the frenzy countdown |
| `tools/weapons/` | Films any weapon |
