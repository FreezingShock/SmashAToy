# Map style

Nate liked this look; match it.

## Signs

- Nate likes the TOY LINE sign and asked for the rest like it: every sign with words is a `PixelSign` (stepped border, title in the header font), its border, edges and back in one color, the Arcade's own or its shop's. `back = "words"` where you can walk behind it, `"panel"` where you only glimpse it.
- `Build.label` is only for words painted on a machine. The Arcade marquees and the neon wall art keep looks of their own.
- Nothing hangs in front of a sign from where players read it (`tests/decor`).
- Roblox draws no text above 100 pixels: `PixelSign` gives a large sign fewer pixels a stud instead.

## Light

- Tune with `Lights.LAMPS`, keep one bloom and one colour grade, keep ceiling fill dim so attractions stand out. Lamps add together.
- Every number is in `shared/LightLooks`, as whole looks: `usual` (Nate's bright one) and the winter ones. `LightLooks.Winter` names the one in use. Compare on one screen in Studio, client side, any number changed: `Kit.run({ { "light", { look = "golden", light = { Brightness = 2.4 } } } })`.
- Phones and low graphics levels drop bloom, blur and sun glare. `Ambient` and `Brightness` alone must leave a scene readable.
- Contrast above about 0.1 crushes the walls and roof to black.
- Sun rays: [sunlight](sunlight.md).
- Tag optional effects `MoodLight` and the few shadow casters `ShadowLight`.
- Previews draw no light but sun rays: judge brightness in Studio photos.
- Look at a room from y 6 to 9, where players do.
