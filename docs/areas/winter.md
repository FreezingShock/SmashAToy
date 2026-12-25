# Winter

The snow, ice, lights and Christmas set pieces of the winter season, in the hall and the base Arcades.

**Read:** the [hall plan](https://claude.ai/artifact/3oJx7c8xYnjrKpnF6WTXtz); [style and light](../reference/map-style.md).

**Check:** `bash tools/test.sh winter_kit flicker map`; look at it with `lune run tools/winter/kit /tmp/k.json`, then `node tools/ui-preview/world.mjs /tmp/k.json /tmp/k`.

## Rules

- `Winter.enabled` is the one switch. Off must be exactly the usual hall, so delete nothing old: choose with `if Winter.enabled`, read when something is built, never at the top of a file.
- Shapes come from `WinterKit`: pure lists of pieces in the caller's space. The hall makes parts of them with `WinterShell.place`; the Arcade looks draw them on the client.
- Colors come from `Winter`. Bulbs wear the tag `WinterTwinkle` and an attribute `Phase`.
- Snow never hides the belt, a floor arrow or a door's runner. Nothing collides.
- No two faces in one plane: `tests/winter_kit` tries every shape with 12 seeds.

## Files

| File | Job |
|---|---|
| `src/shared/Winter.luau` | Pure: the switch and the colors |
| `src/shared/WinterKit.luau` | Pure: snow caps, drifts, floor snow, icicles, fairy lights, snowflake lanterns |
| `src/server/WinterShell.luau` | Lays winter over the hall; makes parts of kit pieces |
| `tools/winter/` | Previews of the kit |
