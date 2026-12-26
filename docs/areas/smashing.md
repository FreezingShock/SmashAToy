# Smashing

Weapons, shots, breaking, loose parts, reactions, frenzy.

**Read:** [attacks](../reference/attacks.md) for anything a weapon does, [game-feel](../reference/game-feel.md) for feedback, [coop](../reference/coop.md) for co-op.

**Check:** `bash tools/test.sh loadout attacks attacks_seen combos weapon_stages combat_cam final_smash pad_edge free_shots shots impacts breaking loose coop coop_play aim toys run held`. Then film the weapon: [previews](../guides/previews.md#weapons).

## Rules

- Ask `Breaking.power` how tough a toy is. Never multiply health anywhere else.
- Weapons change break speed only, never what parts sell for. Weak is slow, never useless.
- Weapons too weak for the usual toy leave the hotbar, never the Backpack or ITEMS (`shared/Loadout` has the rule).
- Dearer weapons never do less a second (`tests/breaking`); compare with `design/tool_balance`.
- A new weapon needs its own `cut` and attack.
- Fists (`bare`) have no Tool: empty hands are `fists`.
- The server decides the break; client jumps are screen-only.
- The fight camera (`client/CombatCam`) only looks: it never aims, delays or blocks an attack. Never set `CameraType` there. Other scenes call `CombatCam.stop()` first.
- Anything that breaks off a toy goes through `ToyPad.spill` or `Loose.add`. Before touching loose parts, read [their rules](../reference/loose-parts.md).
- Every hit on the pad toy shows through `client/Impact`. A new weapon needs a line in `shared/Impacts`.
- The toy being hit may be another player's: `host` on the server, `React.toy()` on the client. Helping takes nothing from its owner.
- Picking up fills the bag; coins are paid at the sale. Tags and bag show sale value.

## Lessons

- A click always shows something.
- 2026-12-26: every toy is mostly plastic by volume, so what a hit sounds or looks like comes from the voxels it took off (`ToyStyle.breaks`), never from the toy.
- R6 adds elbow angles: keep a punch's elbow low at the hit.
- Before posing a body or placing a hit's burst, read [posing](../reference/posing.md).
- Attacks near the toy aim themselves (client/AutoAim). Big toys score aims on 2x2x2 blocks (voxels cost 28 ms).
- A new server message needs its line in `client/Messages` (`tests/messages` checks): piles shipped without `merge` because the test fed the drawing code directly.
- Count pieces from voxels, not hits.
- A thrown weapon still showed in the hand under the fight camera, because the camera's own fading undid `Attack.hide`.
- Arms cannot reach a grip far ahead: turn the waist, or `brace`.

- Before touching the finishing blow, read [game-feel](../reference/game-feel.md#finishing-blow); before a stage, its glow or a held weapon's effects, [weapon stages](../reference/weapon-stages.md).

## Gaps

- Only shared-face toys change eyes.
- A stored half-smashed toy is cut from the top.

## Files

| File | Job |
|---|---|
| `src/client/Weapons.luau` | The weapon in hand: equip, aim, hold to swing, cooldowns |
| `src/client/Messages/Smash.luau` | Server messages: swings, hits, smash meter, pickup |
| `src/server/ToyPad.luau` | The toy on the pad: set, `spill`, finish, and the queue feeding it |
| `src/server/Features/Smash.luau` | Messages: a swing, and what a hit does |
| `src/server/Pickup.luau` | Loose parts going into the bag |
| `src/shared/Tools.luau` | Every weapon: price, power, timing, kind, cut |
| `src/shared/Cuts.luau` | Pure: the voxels each hit takes |
| `src/shared/Aim.luau` | Pure: the best spot for a weapon to attack |
| `src/client/AutoAim.luau` | Keeps that spot worked out, a little each frame |
| `src/shared/Loadout.luau` | Pure: weapons too weak for the hotbar |
| `src/shared/Breaking.luau` | Breaking power: the one place toughness is worked out |
| `src/shared/VoxelGrid.luau` | Pure: carving, merging, falling parts |
| `src/shared/AttackPose.luau` | Reads attack data; its header is the format |
| `src/shared/Attacks/` | One file of timing and poses, or combo style, per weapon |
| `src/shared/Combo.luau` | Pure: makes up every strike of a close-up weapon, and the landing |
| `src/client/Combos.luau` | Which strike is next, and from which side |
| `src/shared/CombatShot.luau` | Pure: the camera angle of every weapon, moment by moment |
| `src/client/CamTrace.luau` | Studio recorder for it |
| `src/client/CombatCam.luau` | The fight camera |
| `src/client/FinalSmash.luau` | The blow that finishes a toy: slow motion, the camera cuts, black bars |
| `src/client/Declutter.luau` | Hides what stands in front of a camera, and puts it back |
| `src/client/SlowMo.luau` | How fast the screen runs while it does |
| `src/client/Ghost.luau` | The shape left behind by a blink |
| `src/client/Strike.luau` | A held weapon's hits and misses |
| `src/client/StageIdle.luau` | Crystal glow, Cosmic streaks |
| `src/client/Flare.luau` | Real light at a blow |
| `src/shared/WeaponGlow.luau` | Pure: a stage's two colors |
| `src/shared/Shots/` | What weapons shoot, throw and drop, as math ([how](../reference/shots.md)) |
| `src/shared/Reactions.luau` | Pure: the pad toy's moods and where its eyes are |
| `src/shared/Frenzy.luau` | Pure: the smash meter and its frenzy |
| `src/shared/Coop.luau` | Pure: team boost, team hits, a helper's share |
| `src/server/Coop.luau` | Who visits whom, who may help, the team on each toy |
| `src/client/Coop.luau` | Whose toy this player is smashing |
| `src/server/ToolView.luau` | Builds the held weapon and its moving groups |
| `src/server/GloveView.luau` | Welds the Fists' gloves to both hands |
| `src/shared/Models/Gloves.luau` | The six pairs of gloves, one for each tier |
| `src/server/ToyView.luau` | Turns a voxel grid into parts and keeps them in step |
| `src/server/Loose.luau` | Loose pieces: cap, landing, pickup, who is told |
| `src/shared/VoxelBounce.luau` | Pure: a piece bouncing off the toy |
| `src/shared/VoxelFlight.luau` | Pure: a piece's flight, from crack to pickup |
| `src/client/Voxels.luau` | Draws loose pieces and the pull into the bag |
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
| `src/shared/Impacts.luau` | Pure: each weapon's hit colors, force, the number's words and motion |
| `src/client/Impact.luau` | Draws the hit and its number |
| `src/client/React.luau` | Wobble, trembling and squeaks, on this screen only |
| `src/client/Meter.luau` | Feeds `SmashMeter.luau` (hud) and the frenzy countdown |
| `tools/weapons/` | Films any weapon |
