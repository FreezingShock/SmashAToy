# Roadmap

## Next

1. Play test in Roblox Studio: physics, UI layout, input, phone screen. Nothing else is trustworthy until this is done.
2. Tune timing windows with real players (the model says a casual player slips on 27% of starter grabs).
3. Search "Smash a Toy" on Roblox and in the USPTO database before publishing.

## Designed, not built

- Glass shatters, rubber bounces, metal needs a stronger hammer (today only the look differs).
- Prize Drum spin with earned tokens only.

## Known gaps

- Vending machines are models only: no buying, stock or odds yet. They stand in a row across the street.
- Stack and Vault vending types are not built. Mythic and Divine have no toys.

- Uncommon toys are 580 and 692 voxels against a 300 target in `src/shared/Economy.luau`, so there are more bag trips than designed.
- The claw machine is built from parts; `art/meshes/claw_machine.fbx` is unused and untried in Studio.

- No session locking on saves. Needed before money or trading.
- Client press time is trusted within 0.6 s, so a cheat script can hit every beat.
- Only the two built-in Roblox sounds. No imported meshes used yet.
- `design/economy_sim.py` models the bag in chunks, the game in voxels, so bag pacing is approximate.
