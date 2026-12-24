# Shots

What the zapper, blaster, dynamite, anvil, rocket, Chompers, nuke, black hole and disc send at a toy. Each is math in `src/shared/Shots/<id>.luau`: `frame(shot, t, put)` puts every piece where it is at time `t`, and `client/Shots` draws them with parts it uses again.

## Two things to draw with

- **Pieces** (`put`): blocks and balls. At most 110 in a frame, three quarters of that on a phone.
- **Sheets** (`Kit.sheet`, `Kit.flat`, `Kit.ray`): soft glowing pictures made of Beams with our own particle sprites. `Glow`, `Halo`, `Spark` and `Smoke` face the camera; `Flash`, `Wave` and `Flare` too, and the floor does not cut them; `Ring` and `Pool` lie flat; `Ray` is a streak. At most `Kit.MostSheets` in a frame, because big see-through pictures are what a phone pays for.

## Building blocks in Kit

`blast` (a whole fireball), `shock` (rings racing out), `spikes` (light thrown out), `debris` (burning lumps), `bolt` (lightning). What leaves the hand is what was in it: `Kit.model` with the held group at scale 1, growing only after (`tests/shots` compares every stage). They take the stage's colors: `Kit.tints(shot, main, second, hot)` gives the weapon's own, halfway to grey, at BASIC and the stage's after that, `Kit.faded` does the same for a list, `Kit.color` hands them to the particles, `Kit.pick` every color at COSMIC and those of a gem at CRYSTAL. `shot.pale` is the nuke's: Nate wants its blast as bright as it is.

## Rules

- `Kit.count(shot, n)` for anything there are many of: phones and other players' shots draw fewer.
- `Kit.calm(shot, clear)` on every big flash, or Reduce flashing does nothing for it.
- White is for the first few frames and the core only. Glows add up: three white ones on a spot hide the colors and the toy.
- Put a scene in front of the toy, not at its middle: the black hole and the giant jaws were invisible inside it.
- `Shots.extra(name, fields)` plays something that is not a weapon's own shot, like one bite of the Chompers (`Shots/bite`).

## See it

`TIER=5 MOVE=1 lune run tools/weapons/film rocket /tmp/r.jsonl r15 3 burger_frog side`, then `SIZE=960x540 node tools/weapons/render.mjs`. `MOVE` starts with the second or third attack. A Beam that does not face the camera is wide along its attachments' Y, not Z (`FLAT` in `client/Shots`). The film draws it so; `docs/studio-status.md` says what has been seen.
