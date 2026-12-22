# Gameplay

Claw, smashing, tools, economy and saving.

**Owns:** `src/server/init.server.luau`, `src/server/ClawGame.luau`, `src/shared/Claw.luau`, `src/client/ClawGame.luau`, `src/client/ClawHud.luau`, `src/shared/Grip.luau`, `src/client/Grips.luau`, `src/client/Reveal.luau`, `src/client/RevealCards.luau`, `src/client/RevealLight.luau`, `src/shared/Odds.luau`, `src/client/ClawMenu.luau`, `tools/claw/`, `src/server/Loose.luau`, `src/server/Save.luau`, `src/server/Vendor/`, `tests/saves.luau`, `src/server/ToolView.luau`, `src/shared/AttackPose.luau`, `src/shared/Attacks/`, `src/client/Attack.luau`, `src/client/Attacks/`, `src/client/Rig.luau`, `src/client/Chain.luau`, `src/client/Prop.luau`, `src/shared/Shots/`, `src/client/Shots.luau`, `tests/shots.luau`, `tools/weapons/`, `src/shared/Rules.luau`, `src/shared/VoxelGrid.luau`, `src/shared/Economy.luau`, `src/shared/Breaking.luau`, `src/shared/Config.luau`, `src/shared/Tools.luau`, `src/shared/Cuts.luau`, `src/shared/Codex.luau`, `src/shared/Traits.luau`, `src/shared/Aura.luau`, `src/shared/Bags.luau`, `src/server/BagView.luau`, `src/shared/Reactions.luau`, `src/shared/Frenzy.luau`, `src/server/Mood.luau`, `src/client/React.luau`, `src/client/Meter.luau`, `src/shared/Sprint.luau`, `src/client/Sprint.luau`, `tests/sprint.luau`, `design/`

**Read:** [attacks](../reference/attacks.md) for anything a weapon does, [design](../reference/design.md), [architecture](../reference/architecture.md), [game-feel](../reference/game-feel.md) for feedback work, `.claude/rules/game-code.md`

**Check:** `lune run tests/run`, `lune run tests/traits`, `tests/breaking` and `lune run tests/claw`, under a minute each. For how the claw looks, film it: see `tools/claw/film.luau`. A price or value change also needs `python design/economy_sim.py` (see `.claude/rules/economy.md`).

## Workers

- Hand play stays the best paid: worker rates are below 100%, the Basher stops at `Workers.SmashFloor`, the Stocker only reloads toys already won, the Core is the player's, nothing runs offline. Keep these when adding a job.
- The server sends walk legs and actions, never positions every frame. Workers walk straight lines around the pad (`Crew.route`).
- Spare workers break their own toys at the three stations (`StationWork`, numbers in `Workers.Station`), paying coins per swing; a Sweeper without one tidies the others. It earns while the player idles: keep a full crew under hand play.

## Lessons

- Draw a weapon's flight and blast as a function of time (`src/shared/Shots/`), then film it (`docs/reference/attacks.md`): the preview is the game's own code, and flat orange fireballs and a hovering anvil showed up at once.
- Judge pacing with walking and every coin sink counted, and read values from `Economy` in tests: a sim without sinks looked far kinder than play.
- Ask `Breaking.power` for how tough a toy is; never multiply health elsewhere.
- Keep claw overlays out of the top middle, where the claw hangs: a card row there hid it. Nate wants the arrow cards in a centred row along the bottom.
- Studio bloom multiplies glow: overlay fill, a light inside the toy, white neon and reflectance added up and bleached a Galaxy toy that looked fine in the preview renders.
- Judge a drag by where the finger went, sent as timed points the server replays, not by "done" from the client. Give fingers slack (`Config.Claw.DotSlack`) or the same game is harder on a phone.
- Film a screen before judging it: the claw covered the top bar and the cards covered the prize. Keep moving things behind a prize or below its base, or they hide it.
- When a player can choose among random rolls, balance for the best of the shelf, not the average: four visible rolls doubled the effect of traits.
- A machine that keeps its toys between plays shows few new rolls, which made the game about 20% longer; swapping two plain toys after each win (`Economy.Qte.freshToys`) put the pacing back.
- In tests, change a shared module through `Mock.require`; `Mock.run` returns a separate copy. The mock's claw picks its timing game at random, so never assume which one comes up.
- After adding a toy, price, tool or unlock, check the player can get it, nothing advertises what does not exist, and the code matches the design (Orvale shipped both; per-material breaking sat unbuilt).
- A new tool needs its own `cut` and its own attack, or it feels like the same hit with other numbers. Pose with angles about the body, not the joint: R6 joints are turned on their sides, and `client/Rig.luau` already converts. Film both bodies.
- Merge small voxels into blocks and keep debris caps per player, or one player's smash deletes another's parts.
- Scale per-item bonuses to the number of items: a sell bonus sized for 8 toys stacked to +344% with 50.

## Saves

- A field with an empty default: add it to `Rules.newData` and `Rules.sanitize`. A changed meaning or shape: also bump `Rules.VERSION` and add a step to `MIGRATIONS`.
- `session.data` is the stored table. Change it and the next autosave has it; never replace it.
- Refer to things by string id and keep ids you do not know.
- Never edit `src/server/Vendor/`. Replace the whole file to update it.
- A new store name in `Config.Save.Store` starts every player over.

## Bags and stored toys

- Bag n is level n-1 of the `bag` upgrade (`src/shared/Bags.luau`). Read capacity with `Rules.stat(data, economy, "bag")`, which follows the bag worn (`data.bag`, 0 = biggest).
- Toys waiting to be smashed are in `data.stash` (up to `Rules.StashMax`), same record as `data.pad`. Move whole records, so anything a toy carries comes with it. `stash` is also the queue on the belt, front first: an empty pad takes `stash[1]` after `Config.Conveyor.Wait`, and a new win joins the back. A toy put away while nothing else waits stays put (`session.held`). The Stocker fetches only when the line is empty. Change record and pad in one step, never across a wait, or a rejoin loses or doubles a toy.

## Gaps

- Reactions and the smash meter are untested in Studio. Squeaks use a pitched built-in ping until a real sound is uploaded. 20 of 50 toys change their eyes; the rest only get a mood bubble.
- A stored half-smashed toy is rebuilt by cutting the same number of voxels off the top, not the exact shape; parts left hanging fall out as loose parts.
- `design/economy_sim.py` does not count frenzies, toy bonuses, codex rewards or workers and their stations, and models the bag in chunks. Prices and payouts have not been playtested since the 2026-12-22 retunes.
- Traits were seen in Studio on 2026-12-22 (Galaxy, 120 fps on a computer). The softer glow after that, and phones, are unchecked.
- The 14 tools and the attack system have only been run on the mock engine. Check in Studio: that poses beat the walking animation, that the body darting to the toy never shoves the player, looks, sounds, the 14-slot hotbar on a phone and the pulled-part arcs need a Studio play test. Sprinting (`client/Sprint.luau`, numbers in `shared/Sprint.luau`) has only run on the mock engine and the previewer. Check in Studio: the speed, the bar by the jump button on a real phone, L3, and that Shift no longer toggles shift lock.
- Designed, not built: glass, rubber and metal behavior (materials only change breaking power, not felt in Studio), the Prize Drum spin (earned tokens only), vending buying, stock and odds. Sound is only the two built-in Roblox sounds.
- Saving has never run against real data stores: it needs a published test place with API access.
- Book set rewards are coins only, sized by the design thread's sim; a machine counts once the player walks within `Config.Codex.SeeRange` of a model spawned by `ModelLoader`.
- The toys in a claw machine are not saved, so rejoining refills it with new rolls. Only the room's owner sees them.
- Client press time is trusted within 0.6 s, so a cheat script can hit every beat and brace every arrow.
- The arrow drift has only been played on the mock engine. How hard it pushes and the brace window need a play test. Circle and path timing (`Economy.Qte`) has only been played by scripts, not people.
- Workers are `Cast` characters (`worker_*`); tools and tier outfits are in `src/shared/Outfit.luau`. Not seen in Studio.
