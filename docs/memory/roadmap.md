# Roadmap

## Next

1. Play test in Roblox Studio: physics, UI layout, input, phone screen. Nothing else is trustworthy until this is done.
2. Tune timing windows with real players (the model says a casual player slips on 27% of starter grabs).
3. Search "Smash a Toy" on Roblox and in the USPTO database before publishing.

## Designed, not built

- Glass shatters, rubber bounces, metal needs a stronger hammer (today only the look differs).
- Prize Drum spin with earned tokens only.

## Known gaps

- No session locking on saves. Needed before money or trading.
- Client press time is trusted within 0.6 s, so a cheat script can hit every beat.
- Only the two built-in Roblox sounds. No imported meshes.
- `design/economy_sim.py` models the bag in chunks, the game in voxels, so bag pacing is approximate.
