# Attacks

How a weapon swings, meets the toy and shows on every screen. The format of the data is at the top of `src/shared/AttackPose.luau`.

| Piece | Where |
|---|---|
| Model, in groups that move | `src/shared/Models/Tools/<id>.luau` |
| Timing and poses | `src/shared/Attacks/<id>.luau` |
| Effects of its own (optional) | `src/client/Attacks/<id>.luau`: functions `start`, `hit`, `launch`, `bite`, or any name in `events` |
| Break pattern, power, cooldown | `src/shared/Cuts.luau`, `src/shared/Tools.luau` |

Stages, glow and effects: [weapon stages](weapon-stages.md).

## What happens on a press

1. The client plays the attack at once (`Attack.play`) and sends `swing`.
2. The server checks it, tells players within `Config.Attack.Tell` studs (`attack`), and waits `hit` seconds less the player's ping, so the break lands with the weapon.
3. It strikes and sends `hit`. A weapon with a `delay` sends `launch` first and strikes `delay` later. Copies for other players carry `who`.

Close-up weapons also send `from` (which side of the toy) and `strike` (its number in the combo). The server passes them on to nearby players; they never change what a hit is worth.

A frenzy plays everything faster by the same factor. Damage and cooldowns do not depend on any of this.

## Aiming

The player only holds the button. `client/AutoAim` reads the toy's voxels back from its parts, tries a spread of spots on the near side with the weapon's own cut (`shared/Aim`), and keeps the one where the most comes off, falling pieces included. The press sends that spot as `aim`; the server checks it as before.

This happens within the weapon's `reach` of the pad. Pointing right at the toy makes a shot go for it from up to `Config.Attack.Point` studs. `client/Facing` turns the character to the target for every weapon marked `far`, and holds it there while it walks (not in first person or with shift lock).

## No toy near

The press goes out as `free = true`. The weapon fires at whatever was clicked (`client/FreeAim`), always onto something solid within `Config.Attack.Range`. The server tells players nearby and sends `launch` with `free`, but breaks nothing and starts no cooldown; `Tools.freeGap` sets how often. A weapon still recharging does not fire. Close-up weapons send no target.

## Combos

Hammer, bat, nunchucks, drill and saw have no fixed moves. `src/shared/Combo.luau` makes up every strike from its number and the weapon's `combo` style (in its `Shared/Attacks` file), so the same number looks the same on every screen.

- **Near a toy:** about 3.6 seconds (`Combo.Stay`; time, not strikes, so clicking and holding have one rhythm) on the side the player stands on, then a blink to the side next to it for as many more, and so on round it (`Combo.route`). A few quick strikes share one stop (`per`). `client/Combos` says which side is next, and `client/AutoAim` finds the best spot on that side with room to stand: not near or past the middle of the toy, and not above `Aim.Reach` while anything lower is left, or the player ends up over the room's ceiling.
- **No toy:** the same strikes land on points in the air by the player; the finisher hits the floor.
- **The body:** each kind of strike (`Kinds`) has a path for the weapon, a lean for the body and a flip for the way in. `Attack` works out where the body must be for the weapon's `tip` to be on the spot at the hit.
- **The end:** when no press follows, `Combo.home` brings the body back with a flip, onto both feet, and gives the character back to its walking animation.

## Fists

`bare` in `Shared/Attacks/fists` and `punch` in its combo style. Nothing is held: `client/Weapons` reads the pointer while the character has no Tool (a dragged finger turns the camera instead), the server takes a `fists` swing only with empty hands, and `client/Attack` poses both arms, with the tip at the knuckles of the punching hand. Hands take turns; the finisher is a two-fist slam. Picking the slot already in hand puts a weapon away. Punches never lean or flip the body: it stands upright facing the toy, auto-aim picks spots at the player's own height, and the arms tilt up or down to reach them.

## Reaching the toy

A close-up weapon's body jumps round the toy on screen only, through the root joint. The character itself stands at the edge of the pad: as it swings, `client/PadEdge` slides it straight out over the nearest side, to `Edge` studs from the pad and never further than `Stand` from the middle, so even a Colossal toy neither hides it nor is out of reach. A character already off the pad is not moved. With Reduce Motion on the body cannot jump, so it stands `Room` studs from the toy instead. Further than `Config.Attack.Dash` the body blinks and leaves a ghost (`client/Ghost`). While it is away, `Rig.loosen` stops the limbs bumping into things or pulling on the character. Weapons marked `far` only turn, and their character turns for real. With Reduce Motion on, nothing blinks, flips, rattles or freezes.

## The hit

The server's `hit` carries `share` (how much of the whole toy came off, 0 to 1), `worth` (what those voxels sell for, before bonuses) and `big` (a double hit). `client/Impact` shows it where the weapon touched:

- **Number:** "-12%" over a coin and the amount. It is what the parts are worth, not coins paid, so it has no plus. Bigger and hotter with `Impacts.force`; the newest sits on the hit and pushes older ones up. Weapons marked `joins` (drill, saw) count up in one number.
- **Place:** it hangs in front of the hit, on the camera's line to it and always outside the toy's box, so the toy never hides it but walls do (no `AlwaysOnTop`). It stays on the screen, and comes down from under a banner (`Popups.bannerSpot`) and up from behind the guide card (`Quest.spot`).
- **Burst:** the `impact...` effect of the weapon in its own color and the toy's, a ring of blocks facing the camera, and bits of the toy.
- **Struck blocks** glow for 0.2 s with boxes laid over them, so the toy's own parts are never recolored.
- **Brightness:** `Impacts.glare` turns all of it down close to the camera and on big breaks, and only 24 pieces out of a blast glow at once: together they were a white blur in Studio.
- **Settings:** Reduce Motion stops the jump and the ring, Reduce flashing the glow, and Particles off leaves only the number. Other players' hits get a smaller burst and no number, except a team hit ([coop](coop.md)). Phones show 3 numbers instead of 5.

## Weight

A swing holds on the blow (`freeze`; longer on a combo's last strike and the toy's last hit, `Attack.hold`). `Fx.hit` layers the sounds and kicks the view: under half a stud, none while `CombatCam.calm`, smaller with other fight views, none with Reduce Motion.

## Camera

`client/CombatCam` moves the view while a player attacks their toy: quick moves when it is near, and past `SNAP` studs an instant cut that bounces into place, because long sweeps make people motion sick; the angles are `Shared/CombatShot`.

- **Combos:** the first blows come from the player's side, and the camera stays about where the player has it, a little higher. When the body blinks to another side (`Combos.side`) the camera jumps with it, once, and settles again. It moves in between only if it has lost sight of the player. `CombatShot.seats` lists places that stand back by the size of the toy, all at one height for that toy (`level`), so no jump swaps high for low; the one that sees the player and most of the blows to come on that side wins. If the toy still gets in the way, the seat glides a few studs, never jumping twice within `HOLD` seconds. A pause under `Combo.wait` (0.9 s, or the weapon's interval plus 0.45) carries on the combo, the body and the view, so clicking for each strike looks like holding. Between jumps the view turns only when the player would leave the middle of the screen (`CombatShot.gaze`). Roblox pulls its own camera in to the player's head when something is close behind them; that must not count as first person (`firstPerson` in `client/CombatCam`), or the fight view switches off beside a big toy. What hangs overhead answers no ray, so `CombatShot.shaded` has the ceiling, its opening, the sign and the claws as numbers: change them there too. A new side moves it 26 to 46 degrees round the toy where there is room (`LEAST`, `MOST`), and the first move in is slow (`GENTLE`). The player's own weapon near the camera fades (`clearWeapon`). Loose parts within a few studs of the camera fade out and their price tags hide (`clearView` in `client/Voxels`). It looks at the player and the impact, never from near the floor, with no shake, zoom or tilt (`CombatCam.calm`). Asked for exactly this: a jump and a jolt with every blow was sickening, one steady angle was not wanted either.
- **Shots:** a wind-up over the shoulder, then the weapon's own scene: beside the rocket, up after the anvil and down with it, round the target and under the nuke, then back for the cloud. A shot module's `at` says where the flying thing is.
- **Kept out of things:** the toy's box (`CombatShot.clear`), the ground, the player, and by a ray and an overlap check walls and other models. The spot that goes on screen is checked once more, since keeping off the toy can push it into a post. The last bit of the way home is left to Roblox's own camera.
- **Attacking meanwhile:** nothing waits for the camera. `Plans` gives each shot a `rank`; a lesser attack takes the camera once the bigger one has landed (`lock`), an equal or bigger one at once.
- **The player's own view** keeps running underneath: turning and zooming still steer, walking calms a combo to a third and ends a scene that has landed, and it always comes back to exactly that view.
- **Off** with Reduce Motion, in first person, and with the Action camera setting (OFF, LOW, FULL).

## Shots

What a weapon shoots, throws or drops is a function of time in `src/shared/Shots/<id>.luau` (format in `Kit.luau`): where each piece is, and which particles, sounds and lights go off when. `src/client/Shots.luau` plays it for anyone near and `client/Attacks/<id>.luau` starts it. The server's break lands `delay` after the launch, so every blast is timed from there. `lune run tests/shots` checks each frame, the piece limit and Reduce flashing.

## Rules

- Write only `Transform`, in `PreSimulation`. Roblox applies it after that step, and newer characters use AnimationConstraints whose `C0` is read-only ([docs](https://create.roblox.com/docs/reference/engine/classes/AnimationConstraint)).
- A weapon stays under 60 pieces. A blow that repeats must land before the next one can start.
- `lune run tests/combos` holds the button for real, with and without a toy. `lune run tests/attacks` checks the data and that the tip meets the target on both bodies; `lune run tests/attacks_seen` checks the server's timing and who is told.

## See it

Film it: [previews](../guides/previews.md#weapons). Poses and timing are the game's own. Particles and light are only close.
