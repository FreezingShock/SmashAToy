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

A frenzy plays everything faster by the same factor. Damage and cooldowns do not depend on any of this.

## Aiming

The player only holds the button. `client/AutoAim` reads the toy's voxels back from its parts, tries a spread of spots on the near side with the weapon's own cut (`shared/Aim`), and keeps the one where the most comes off, falling pieces included. The press sends that spot as `aim`; the server checks it as before.

This happens within the weapon's `reach` of the pad. Pointing right at the toy makes a shot go for it from up to `Config.Attack.Point` studs. `client/Facing` turns the character to the target for every weapon marked `far`, and holds it there while it walks (not in first person or with shift lock).

## No toy near

The press goes out as `free = true`. The weapon fires at whatever was clicked (`client/FreeAim`), always onto something solid within `Config.Attack.Range`. The server tells players nearby and sends `launch` with `free`, but breaks nothing and starts no cooldown; `Tools.freeGap` sets how often. A weapon still recharging does not fire. Melee swings send no target.

## Reaching the toy

The server lets a player hit from up to 18 studs, so the body darts to the toy on screen: `Attack` works out where the weapon's `tip` will be at the hit and shifts the body so it lands on the target, up to `Config.Attack.Step` along and `Leap` up. The character itself does not move. Weapons marked `far` only turn, and their character turns for real. With Reduce Motion on nothing darts, rattles or freezes.

## Shots

What a weapon shoots, throws or drops is a function of time in `src/shared/Shots/<id>.luau` (format in `Kit.luau`): where each piece is, and which particles, sounds and lights go off when. `src/client/Shots.luau` plays it for anyone near and `client/Attacks/<id>.luau` starts it. The server's break lands `delay` after the launch, so every blast is timed from there. `lune run tests/shots` checks each frame, the piece limit and Reduce flashing.

## Rules

- Write only `Transform`, in `PreSimulation`. Roblox applies it after that step, and newer characters use AnimationConstraints whose `C0` is read-only ([docs](https://create.roblox.com/docs/reference/engine/classes/AnimationConstraint)).
- A weapon stays under 60 pieces. A blow that repeats must land before the next one can start.
- `lune run tests/attacks` checks the data and that the tip meets the target on both bodies; `lune run tests/attacks_seen` checks the server's timing and who is told.

## See it

Film it: [previews](../guides/previews.md#weapons). Poses, breaks and timing are the game's own. Particles, loose parts and light are only close.
