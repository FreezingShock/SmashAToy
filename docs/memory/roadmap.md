# Roadmap

## Next

- Toy bonuses cut simulated full progression from 43 to 36 minutes. After playtests, decide whether upgrade costs should rise.

1. Play test in Roblox Studio: physics, UI layout, input, phone screen. Nothing else is trustworthy until this is done.
2. Tune timing windows with real players (the model says a casual player slips on 27% of starter grabs).
3. Search "Smash a Toy" on Roblox and in the USPTO database before publishing.

## Suggested by the Orvale handoff, not decided

- Something to smash at spawn: a new player gets a hammer and an empty pad.
- Toy book with greyed-out unseen toys and milestone rewards.
- Short skippable tutorial; a finished step never un-finishes.
- The pickup streak and other targets in `docs/reference/game-feel.md`.
- Extend the economy simulation to report hours to obtain each thing.

## Designed, not built

- Glass shatters, rubber bounces, metal needs a stronger hammer (today only the look differs).
- Prize Drum spin with earned tokens only.

## Known gaps

- Legendary to Divine toys and the three new tiers have never been loaded in Studio: check part count (up to 335 per toy), frame rate, and whether 15-stud toys fit the pad and claw machine.
- Seven-tier pacing and prices have not been re-simulated with toy bonuses.

- Vending machines are models only: no buying, stock or odds yet. They stand in a row across the street.
- The claw machine is built from parts; `art/meshes/claw_machine.fbx` is unused and untried in Studio.

- No session locking on saves. Needed before money or trading ([ProfileStore](https://madstudioroblox.github.io/ProfileStore/) is a common library).
- Saved data has no version number, so there is no way to migrate it.
- A saved half-smashed toy with an unknown id is discarded on load.
- Client press time is trusted within 0.6 s, so a cheat script can hit every beat.
- Only the two built-in Roblox sounds. No imported meshes used yet.
- `design/economy_sim.py` models the bag in chunks, the game in bag units, so bag pacing is approximate.
- Toys now have 160 to 390 parts each. A full server with shelves of trophies could reach about 30,000 parts; check frame rate on a phone in Studio.
