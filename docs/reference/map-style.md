# Map style

Nate liked it; match it: [map style](../reference/map-style.md).

## Signs

- Nate likes the TOY LINE sign and asked for the rest like it: every sign with words is a `PixelSign` (stepped border, title in the header font), its border, edges and back in one color, the Arcade's own or its shop's. `back = "words"` where you can walk behind it, `"panel"` where you only glimpse it.
- `Build.label` is only for words painted on a machine. The Arcade marquees, the claw upgrade board and the neon wall art keep looks of their own.
- Nothing hangs in front of a sign from where players read it (`tests/decor`).
- Roblox draws no text above 100 pixels: `PixelSign` gives a large sign fewer pixels a stud instead.

## Light

- Tune with `Lights.LAMPS`, keep one bloom and one colour grade, keep ceiling fill dim so attractions stand out. Lamps add together.
- Sun rays: [sunlight](sunlight.md).
- Tag optional effects `MoodLight` and the few shadow casters `ShadowLight`.
- Previews draw no light but sun rays: judge brightness in Studio photos.
- Look at a room from y 6 to 9, where players do.
