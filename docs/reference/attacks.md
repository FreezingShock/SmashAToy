# Attacks

How a weapon swings, meets the toy and shows on every screen. The format of the data is at the top of `src/shared/AttackPose.luau`.

| Piece | Where |
|---|---|
| Model, in groups that move | `src/shared/Models/Tools/<id>.luau` |
| Timing and poses | `src/shared/Attacks/<id>.luau` |
| Effects of its own (optional) | `src/client/Attacks/<id>.luau`: functions `start`, `hit`, `launch`, `bite`, or any name in `events` |
| Break pattern, power, cooldown | `src/shared/Cuts.luau`, `src/shared/Tools.luau` |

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

- **Near a toy:** strikes go round it: in front, one side, behind, the other side, then a finisher over the top. A few quick strikes share one place (`per`). `client/Combos` says which side is next, and `client/AutoAim` finds the best spot on that side with room to stand.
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
- **Place:** it hangs in front of the hit, on the camera's line to it and always outside the toy's box, so the toy never hides it but walls do (no `AlwaysOnTop`). It stays on the screen, and comes down from under a banner (`Popups.bannerSpot`).
- **Burst:** the `impact...` effect of the weapon in its own color and the toy's, a ring of blocks facing the camera, and bits of the toy.
- **Struck blocks** glow for 0.2 s with boxes laid over them, so the toy's own parts are never recolored.
- **Brightness:** `Impacts.glare` turns all of it down close to the camera and on big breaks, and only 24 pieces out of a blast glow at once: together they were a white blur in Studio.
- **Settings:** Reduce Motion stops the jump and the ring, Reduce flashing the glow, and Particles off leaves only the number. Other players' hits get a smaller burst and no number. Phones show 3 numbers instead of 5.

## Weight

- **Hold:** the swing stops on the blow for the weapon's `freeze`. The last strike of a combo holds 35 ms longer, never more than 110 ms in all. The blow that finishes a toy holds again (`Attack.hold`).
- **Kick:** `Fx.shake` is one short dip to the side and down, alternating sides, never more than half a stud, and none with Reduce Motion. A double hit kicks harder. While the fight camera has the view, a close-up combo gets no kick and anything else 40% less. `CombatCam` has its own zoom punch.
- **Sound:** `Fx.hit` plays the weapon, lower for a double hit, and the toy breaking under it when a real chunk comes off.

## Camera

`client/CombatCam` moves the view while a player attacks their toy: quick moves when it is near, and past `SNAP` studs an instant cut that bounces into place, because long sweeps make people motion sick; the angles are `Shared/CombatShot`.

- **Combos:** it snaps to each new place with the body and holds still there, one of four looks per combo, low and side on for the finisher. The first strikes move it part of the way, so a single click is a small move.
- **Shots:** a wind-up over the shoulder, then the weapon's own scene: beside the rocket, up after the anvil and down with it, round the target and under the nuke, then back for the cloud. A shot module's `at` says where the flying thing is.
- **Kept out of things:** the toy's box (`CombatShot.clear`), the ground, the player, and by a ray and an overlap check walls and other models. The last bit of the way home is left to Roblox's own camera.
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

Film it: [previews](../guides/previews.md#weapons). Poses, breaks and timing are the game's own. Particles, loose parts and light are only close.
