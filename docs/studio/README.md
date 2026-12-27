# Waiting to be seen in Studio

One small file per check, so branches never edit the same list. (`docs/studio-status.md` was in 14 of 17 open pull requests on 2026-12-24, and every merge made the others conflict.)

## Add one

`docs/studio/<feature>.md`, in the pull request that builds the feature:

```
# What a player would call it
- Area: claw
- Needs: desktop, phone
- Do: the shortest way there, with the StudioKit command if there is one
- Look for: what right looks like, and the one thing most likely to be wrong
```

- **Area** is the name of a card in `docs/areas/`.
- **Needs** is any of `desktop`, `phone` (Studio's phone view), `gamepad`, `real phone`, `two players`, `live` (only the published game shows it), `nate` (a matter of taste).
- Only what tests and previews cannot show: light, glow, physics, real input, frame rate, Roblox's own windows. A check a script could do belongs in `src/shared/StudioChecks/`.
- The same feature again? Rewrite its file.

## Work through them

`python3 tools/studio/queue.py [area]` lists them by what they need, with the older rows still in `docs/studio-status.md`. The Studio thread looks, writes a row under "Seen" there, and deletes the file. A failed check keeps its file, with the fault added.

On nights the computer is free the Studio thread works through the list, one area at a time and one pull request per area. The claw goes first for now (Nate, 2026-12-27). Drop a check without looking only when its feature was removed or rebuilt, or a newer check covers it, and say which in the pull request. Age alone is no reason; not sure means keep it.
