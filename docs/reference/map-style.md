# Map style

Nate liked this look; match it.

## Signs

- Nate likes the TOY LINE sign and asked for the rest like it: every sign with words is a `PixelSign` (stepped border, title in the header font), its border, edges and back in one color, the Arcade's own or its shop's. `back = "words"` where you can walk behind it, `"panel"` where you only glimpse it.
- `Build.label` is only for words painted on a machine. The Arcade marquees and the neon wall art keep looks of their own.
- Nothing hangs in front of a sign from where players read it (`tests/decor`).
- Roblox draws no text above 100 pixels: `PixelSign` gives a large sign fewer pixels a stud instead.

## Light

- Tune lamps with a look's `lamps`, keep one bloom and one colour grade, keep ceiling fill dim so attractions stand out. Lamps add together.
- Every number is in `shared/LightLooks`, as whole looks: `usual` (Nate's bright one) and the winter ones. A look brings its light, haze, grade, bloom, sun or moon shafts, lamp strength and the building's paint. `LightLooks.Winter` names the one in use. Compare on one screen in Studio, client side, any number changed: `Kit.run({ { "light", { look = "lantern", light = { Brightness = 2 } } } })`.
- No light shows on near-black paint: the first winter round changed only light, and the roof and walls stayed black voids in every look. Change `paint` first. A builder uses `LightLooks.Paint`'s colors, which `LightLooks.paint` swaps for the look's.
- `art/source/sky.py` draws the skies. Along a face's edges the picture depends on height alone, so the faces join however Roblox turns them: keep detail in the middle.
- The server hangs Roblox's clouds; each player's screen swaps in the look's own sky only once all six faces have loaded (`hangSky` in client `Atmosphere`), so a refused picture never leaves a black sky. `OwnSky` on Lighting says which one is up. A sky picture goes nearly black when `ClockTime` is night.
- `Contrast` takes the same step off every dark color: near 0 in a dusk look, or the roof turns black.
- `Haze` whitens the sky over the glass roof; keep it near 0 for a blue one.
- Phones and low graphics levels drop bloom, blur and sun glare. `Ambient` and `Brightness` alone must leave a scene readable.
- Sun rays: [sunlight](sunlight.md).
- Tag optional effects `MoodLight` and the few shadow casters `ShadowLight`.
- Previews draw no light but sun rays: judge brightness in Studio photos.
- Look at a room from y 6 to 9, where players do.
