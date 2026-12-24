# Loose parts and piles

The rules for what breaks off a toy. Area card: [smashing](../areas/smashing.md).

- Loose pieces are not parts on the server and have no physics. `server/Loose` keeps the list (what each holds, where it lies, when it lands), `shared/VoxelFlight` is the flight, `client/Voxels` draws it. All that breaks off goes through `ToyPad.spill` or `Loose.add`.
- Pieces bounce off and rest on the toy (`shared/VoxelBounce`), low and near the sides only.
- Merge small voxels into blocks and keep the cap per player (`Config.Debris`). Past it, voxels and value fold into a piece already there.
- Pieces scale with what broke off (`VoxelsPerPiece`); `tool.pieces` only counts for light hits. Value and bag space never change.
- Old pieces join into piles (`merge`), `PilesAtOnce` at a time: one go cost a 70 ms frame. Cores never do.
- A big break is placed `PerFrame` pieces a frame (`queue`); a piece can be picked up once placed.
- A new player's first toy collects itself: three seconds after it breaks, every part in the Arcade flies into the bag (`Pickup.first`).
- On a phone a part nearer the camera than 11 studs wears no price tag: it would fill the joystick corner.
- No Highlight, light, script or loop per piece. Glow is `PileGlow`.
